# Short-lived test VM (B7a): proves the OpenBao image (proxmox-images#27) on a clone of the openbao
# template. Uses the real openbao-1 name and IP so its step cert (ACME http-01) and DNS match; its peers
# don't exist, so raft runs as a single node. Pool `general` and a throwaway seal key: this is not the
# real cluster (that's the desktop-applied `sensitive` root in B7b). The data disk is scsi1, which the
# image's format_mount.sh expects. Removed in a later PR by deleting this module call (that bypasses
# data-vm's prevent_destroy).
module "openbao-1-test" {
  source                = "./modules/vm"
  name                  = "openbao-1.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_openbao
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "general"
  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.52/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix

  cpu              = 1
  memory           = 2 * 1024
  additional_disks = [10]
  replacement      = 1
}
