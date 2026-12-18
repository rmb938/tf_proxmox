# Short-lived test VM: proves the least-privilege `apply` token can clone a template from pool `images`
# into pool `general`, create a data disk, start the VM and read its agent IPs. Removed in a follow-up PR
# (deleting the module call also bypasses data-vm's prevent_destroy).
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

  cpu              = 1
  memory           = 1024
  additional_disks = [1]
  replacement      = 1
}
