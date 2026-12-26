terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
    }
  }
}

data "proxmox_virtual_environment_vms" "family" {
  tags = [
    "image",
    "family-${var.image_family}",
    "latest",
  ]

  filter {
    name   = "template"
    values = ["true"]
  }
}

module "data_vm" {
  count        = length(var.additional_disks)
  name         = "${var.name}-${count.index}"
  source       = "../data-vm"
  node_name    = data.proxmox_virtual_environment_vms.family.vms[0].node_name
  pool_id      = var.pool_id
  datastore_id = var.datastore_id
  size         = var.additional_disks[count.index]
}

resource "terraform_data" "replacement" {
  input = var.replacement
}

resource "proxmox_virtual_environment_file" "user_data" {
  content_type = "snippets"
  datastore_id = var.snippets_datastore_id
  node_name    = data.proxmox_virtual_environment_vms.family.vms[0].node_name
  # Snippets can't be uploaded through the API. SFTP writes them as the SSH user into a directory it owns,
  # so the user needs no sudo on the host (the default `stream` mode uses `sudo tee`).
  upload_mode = "sftp"

  source_raw {
    data = <<-EOF
#cloud-config
manage_etc_hosts: true
hostname: ${split(".", "${var.name}")[0]}
fqdn: ${var.name}
users:
  - name: ubuntu
    ssh_authorized_keys: ${jsonencode(var.ssh_authorized_keys)}
${var.cloud_config}
EOF

    file_name = "${var.name}-user-data-cloud-config.yaml"
  }
}

resource "random_uuid" "instance_id" {
}

resource "proxmox_virtual_environment_file" "meta_data" {
  content_type = "snippets"
  datastore_id = var.snippets_datastore_id
  node_name    = data.proxmox_virtual_environment_vms.family.vms[0].node_name
  upload_mode  = "sftp"

  source_raw {
    data = <<-EOF
instance-id: ${random_uuid.instance_id.result}
local-hostname: ${var.name}
hostname: ${split(".", "${var.name}")[0]}
EOF

    file_name = "${var.name}-meta-data-cloud-config.yaml"
  }
}

resource "proxmox_virtual_environment_vm" "vm" {
  lifecycle {
    ignore_changes = [
      // ignore changes to clone vm id
      // since we don't want to remake every family update
      // we only want to update it when we tell it to
      clone[0].vm_id,
      // we also don't want to update tags since it'll
      // pull from the new image
      tags,
      // Ignore description so it's not updated with timestamp
      description,

      // ignoring disk size for manual resizing
      disk,

      // ignoring user data changes
      initialization[0].user_data_file_id,
    ]

    // trigger for manual rebuilds
    replace_triggered_by = [
      terraform_data.replacement
    ]
  }

  name = var.name

  // Sadly this is in UTC, tf has no way to get local timezone
  description = "Managed by Terraform, Deployed on ${formatdate("YYYY-MM-DD'T'hh:mm:ss-ZZZZZ", timestamp())}"

  node_name = data.proxmox_virtual_environment_vms.family.vms[0].node_name
  pool_id   = var.pool_id

  tags = [for image_tag in setsubtract(data.proxmox_virtual_environment_vms.family.vms[0].tags, ["latest", "image"]) : "image-${image_tag}"]

  clone {
    datastore_id = var.datastore_id
    vm_id        = data.proxmox_virtual_environment_vms.family.vms[0].vm_id
    full         = true
  }

  dynamic "disk" {
    for_each = { for idx, val in module.data_vm : idx => val }
    iterator = data_vm
    content {
      datastore_id      = data_vm.value.disk["datastore_id"]
      path_in_datastore = data_vm.value.disk["path_in_datastore"]
      size              = data_vm.value.disk["size"]
      # assign from scsi1 and up
      interface = "scsi${data_vm.key + 1}"

      discard  = "on"
      ssd      = true
      iothread = true
    }
  }

  dynamic "hostpci" {
    for_each = var.hostpci_mappings
    content {
      device  = "hostpci${hostpci.key}"
      mapping = hostpci.value
      pcie    = true
    }
  }

  // No startup block: setting startup order needs Sys.Modify on `/`, which CI doesn't get. Services retry
  // until their dependencies are up instead.

  network_device {
    bridge = var.network_device_bridge
    // See firewall.tf.
    firewall = true
  }

  dynamic "network_device" {
    for_each = var.additional_network_device_bridges
    content {
      bridge = network_device.value
    }
  }

  initialization {
    datastore_id = var.datastore_id

    // Without a dns block Proxmox copies the host's /etc/resolv.conf into cloud-init, which is
    // Tailscale MagicDNS (100.100.100.100, ts.net search) on this host. Use the firewall's
    // InfraServers (VLAN 23) addresses instead; every VM using this module is on vmbr0v23.
    // cloud-init applies network config only on first boot (the instance-id is fixed), so
    // existing VMs get this when rebuilt.
    dns {
      domain  = "us-homelab1.hl.rmb938.me"
      servers = ["192.168.23.254", "2001:470:c14c:1::1"]
    }

    ip_config {
      ipv4 {
        address = var.ip_config_ipv4.address
        gateway = var.ip_config_ipv4.gateway
      }
      ipv6 {
        address = "dhcp"
      }
    }

    meta_data_file_id = proxmox_virtual_environment_file.meta_data.id
    user_data_file_id = proxmox_virtual_environment_file.user_data.id
  }

  agent {
    enabled = true
  }

  cpu {
    cores = var.cpu
    // VMs are not migrated, so pass through the host CPU (RDRAND, AES-NI, AVX, ...).
    // This overrides the template's cpu type, so it must match the images.
    type = "host"
  }

  // No rng block: rng0 is inherited from the template on clone and the
  // provider leaves it alone when unset (setting it here needs root@pam).

  memory {
    dedicated = var.memory
  }

  vga {
    memory = 16
    type   = "serial0"
  }
}
