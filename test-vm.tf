# Short-lived test VM (B30b3): proves `bao proxy` in the application image (ansible-application-role#4) and
# the openbao.service ordering in a dependent image (proxmox-images#50), on a clone of the prometheus
# template. Uses the real prometheus name and IP so its step cert (ACME http-01) and DNS match, and because
# .58 is one of the OpenBao nodes' :8200 firewall sources. HAProxy t2 doesn't exist yet, so bootcmd points
# BAO_ADDR straight at openbao-1. OpenBao has no auth/step-cert mount yet, so auto-auth is expected to fail
# (the full lookup-self check is at launch). CONSUL_ROLE is set so the per-boot script starts
# consul-template-consul, which pulls in openbao.service. The data disk is scsi1, which the image's
# 00_format_mount.sh expects. Removed in a later PR by deleting this module call.
module "prometheus-test" {
  source                = "./modules/vm"
  name                  = "prometheus.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_prometheus
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "general"
  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.58/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix

  cpu              = 1
  memory           = 2 * 1024
  additional_disks = [10]
  replacement      = 1

  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=prometheus" >> /etc/cloud-environment
  - /usr/bin/echo "BAO_ADDR=https://openbao-1.us-homelab1.hl.rmb938.me:8200" > /etc/openbao/openbao.env
EOF
}
