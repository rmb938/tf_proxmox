# Short-lived test VM (B13b): proves cloud-init manual_cache_clean (proxmox-images#26) on a clone of the
# hardened template. The bootcmd stands in for the real per-boot CONSUL_ROLE one. A follow-up PR changes
# it (the module ignores user_data_file_id, so the snippet is rewritten under the running VM); after a
# reboot only the original bootcmd must still run. Removed in a later PR.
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

  cloud_config = <<-EOF
bootcmd:
  - date >> /var/tmp/bootcmd-v1
EOF
}
