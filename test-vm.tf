# Short-lived test VM (B21f): proves the application image's units keep retrying while their
# dependencies are down (proxmox-images#33–#37, ansible-application-role#1, ansible-bootstrap-role#15).
# Consul, OpenBao and Elasticsearch don't exist yet and this name has no DNS (so its step cert can't be
# issued), so after 30+ min nothing should be failed and the units should still be restarting.
# CONSUL_ROLE is set so the per-boot script starts the consul-template units. replacement = 2: recheck on a
# fresh clone after ansible-application-role#2 (no-block consul-template start) and ansible-bootstrap-role#16
# (openipmi disabled). Removed in a later PR by
# deleting this module call.
module "application-test" {
  source                = "./modules/vm"
  name                  = "test-vm.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_application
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
  memory      = 1 * 1024
  replacement = 2

  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=test-vm" >> /etc/cloud-environment
EOF
}
