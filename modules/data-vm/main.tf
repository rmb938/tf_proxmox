terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
    }
  }
}

resource "random_uuid" "data_vm" {
}

# https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_vm#example-attached-disks
resource "proxmox_virtual_environment_vm" "data_vm" {
  lifecycle {
    prevent_destroy = true

    ignore_changes = [
      // unsure if this is needed, but just incase
      disk[0].size
    ]
  }

  cpu {
    cores = 1
  }

  name      = "data-${random_uuid.data_vm.result}"
  node_name = var.node_name
  pool_id   = var.pool_id
  started   = false
  on_boot   = false

  // No tags: PVE checks tag permissions at create against /vms/<new id> only, ignoring the pool, so the CI
  // token (which has VM.Config.Options only through pool `general`) gets a 403. Description is checked
  // against the pool.
  description = "Data disk for ${var.name}"

  // No network_device block: the VM gets no NIC (it only holds a disk and is never started). Any bridge,
  // even a missing one, needs SDN.Use on it at create, which the CI token has only for real bridges.

  disk {
    datastore_id = var.datastore_id
    file_format  = "qcow2"
    interface    = "scsi1"
    size         = var.size
  }

}
