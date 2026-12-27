# Short-lived test VM (B50c, then B50c2): the hashi-consul server image (proxmox-images#65) on a fresh clone.
# Uses the real hashi-consul-1 name and IP: the image picks its OpenBao node from the hostname
# (hashi-consul-N → openbao-N), the step cert (ACME http-01) and DNS must match, and .55 is one of the
# OpenBao nodes' :8200 firewall sources. OpenBao has no auth/step-cert mount or secret/consul/* data yet,
# so the consul-template units are expected to keep retrying, not fail. B50c2 then runs a throwaway
# `bao server -dev` on this VM for the Connect CA check. CONSUL_ROLE is set like the other families. The data
# disk is scsi1, which the image's 00_format_mount.sh expects. Removed in a later PR by deleting this module call.
module "hashi-consul-test" {
  source                = "./modules/vm"
  name                  = "hashi-consul-1.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_hashi_consul
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "general"
  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.55/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix

  cpu              = 1
  memory           = 2 * 1024
  additional_disks = [10]
  replacement      = 1

  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=hashi-consul" >> /etc/cloud-environment
EOF
}
