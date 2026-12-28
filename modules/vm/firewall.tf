// Firewall on net0 so the hypervisor enforces which IPs and MAC this VM may use: a VM can't claim another
// host's IP (ipfilter also filters ARP) or MAC. Only net0 gets it; additional NICs (OpenStack provider and
// tunnel networks) carry other hosts' addresses, where OVN port security does this job instead.
//
// These resources need the VM's ID, so they're created just after the VM starts. Until then a new VM is
// fail-closed, not unfiltered: templates carry enable/ipfilter/macfilter (proxmox-images build-image.sh)
// and Proxmox copies them on clone, so with no ipset yet only the MAC-derived link-local passes. First-boot
// network calls may fail once and need to retry.

locals {
  ipv4_address = split("/", var.ip_config_ipv4.address)[0]

  // prometheus.tf; the only source allowed to the metrics ports below.
  prometheus_ipv4 = "192.168.23.58"

  // SLAAC EUI-64 address: the MAC with the universal/local bit (0x02 of the first octet) flipped and ff:fe
  // inserted in the middle. Terraform has no bitwise operators, so the bit is flipped arithmetically.
  mac_octets = [for o in split(":", proxmox_virtual_environment_vm.vm.network_device[0].mac_address) : parseint(o, 16)]
  mac_first  = local.mac_octets[0] + (floor(local.mac_octets[0] / 2) % 2 == 0 ? 2 : -2)
  ipv6_address = join(":", [
    trimsuffix(var.ipv6_slaac_prefix, "::/64"),
    format("%x", local.mac_first * 256 + local.mac_octets[1]),
    format("%x", local.mac_octets[2] * 256 + 255),
    format("%x", 254 * 256 + local.mac_octets[3]),
    format("%x", local.mac_octets[4] * 256 + local.mac_octets[5]),
  ])
}

resource "proxmox_virtual_environment_firewall_options" "vm" {
  node_name = proxmox_virtual_environment_vm.vm.node_name
  vm_id     = proxmox_virtual_environment_vm.vm.vm_id

  enabled   = true
  ipfilter  = true
  macfilter = true
  // IPv4 is static. Off, the VM also can't take an address from a DHCP server.
  dhcp = false
  // IPv6 neighbour discovery and SLAAC need it.
  ndp = true
  // The VM may not act as an IPv6 router.
  radv          = false
  input_policy  = "ACCEPT"
  output_policy = "ACCEPT"

  // Enable filtering only once the VM's addresses are allowed, or they'd be dropped in between.
  depends_on = [proxmox_virtual_environment_firewall_ipset.ipfilter_net0]
}

// ipfilter allows only the addresses in this set (plus the MAC-derived link-local address) on net0.
resource "proxmox_virtual_environment_firewall_ipset" "ipfilter_net0" {
  node_name = proxmox_virtual_environment_vm.vm.node_name
  vm_id     = proxmox_virtual_environment_vm.vm.vm_id
  name      = "ipfilter-net0"
  comment   = "Managed by Terraform"

  cidr {
    name    = local.ipv4_address
    comment = "static IPv4"
  }

  cidr {
    name    = local.ipv6_address
    comment = "SLAAC EUI-64"
  }

  dynamic "cidr" {
    for_each = var.ipfilter_extra_ipv4
    content {
      name    = cidr.value
      comment = "extra IPv4 (ipfilter_extra_ipv4)"
    }
  }
}

resource "proxmox_virtual_environment_firewall_rules" "vm" {
  node_name = proxmox_virtual_environment_vm.vm.node_name
  vm_id     = proxmox_virtual_environment_vm.vm.vm_id

  // A rogue DHCP server answers from the VM's own (allowed) IP, so ipfilter doesn't catch it.
  rule {
    type    = "out"
    action  = "DROP"
    proto   = "udp"
    sport   = "67"
    dport   = "68"
    comment = "no rogue DHCPv4 server"
  }

  rule {
    type    = "out"
    action  = "DROP"
    proto   = "udp"
    sport   = "547"
    dport   = "546"
    comment = "no rogue DHCPv6 server"
  }

  // Every image runs node-exporter (:9100) and fluent-bit's metrics server (:2020, ansible-bootstrap-role)
  // on all addresses; only Prometheus scrapes them. Its own scrapes of itself stay inside the guest.
  rule {
    type    = "in"
    action  = "ACCEPT"
    proto   = "tcp"
    dport   = "9100"
    source  = local.prometheus_ipv4
    comment = "node-exporter: Prometheus"
  }

  rule {
    type    = "in"
    action  = "ACCEPT"
    proto   = "tcp"
    dport   = "2020"
    source  = local.prometheus_ipv4
    comment = "fluent-bit metrics: Prometheus"
  }

  rule {
    type    = "in"
    action  = "DROP"
    proto   = "tcp"
    dport   = "9100"
    comment = "node-exporter: everyone else"
  }

  rule {
    type    = "in"
    action  = "DROP"
    proto   = "tcp"
    dport   = "2020"
    comment = "fluent-bit metrics: everyone else"
  }

  dynamic "rule" {
    for_each = var.firewall_rules
    content {
      type    = rule.value.type
      action  = rule.value.action
      proto   = rule.value.proto
      source  = rule.value.source
      dest    = rule.value.dest
      sport   = rule.value.sport
      dport   = rule.value.dport
      comment = rule.value.comment
    }
  }
}
