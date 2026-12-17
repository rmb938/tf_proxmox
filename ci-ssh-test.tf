# Temporary: proves CI can upload snippets over Tailscale SSH (needed before the
# host firewall restricts :22 to tailscale0). Remove once the apply succeeds.
module "ci_ssh_test" {
  source       = "./modules/vm"
  name         = "ci-ssh-test.us-homelab1.hl.rmb938.me"
  image_family = local.family_ubuntu_noble_lts_amd64_hardened
  datastore_id = local.freenas_nfs_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.60/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }

  cpu         = 1
  memory      = 1024
  replacement = 1
}
