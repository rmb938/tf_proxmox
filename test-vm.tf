# Short-lived test VM: proves the net0 firewall from modules/vm (ipfilter + macfilter, EUI-64 IPv6 in the
# ipset, rogue DHCP drops) lets the VM's own addresses through and blocks spoofed ones. Removed in a
# follow-up PR.
module "test-vm" {
  source                = "./modules/vm"
  name                  = "test-vm.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_hardened
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "general"
  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.60/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix

  cpu         = 1
  memory      = 1024
  replacement = 1
}
