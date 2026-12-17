# Temporary: proves the split CI credentials work. The apply (env `apply`) creates the VM over the
# admin token + SSH key; the removal PR's plan then refreshes a real VM and its snippets with the
# read-only (PVEAuditor) token. Remove once both have run.
module "ci_token_test" {
  source       = "./modules/vm"
  name         = "ci-token-test.us-homelab1.hl.rmb938.me"
  image_family = local.family_ubuntu_noble_lts_amd64_hardened
  datastore_id = local.freenas_nfs_datastore

  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.60/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }

  cpu    = 1
  memory = 1024
  # 2: rebuilt so its snippets move to ci-snippets (user_data_file_id changes are ignored on live VMs)
  replacement = 2
}
