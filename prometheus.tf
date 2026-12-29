# Prometheus (proxmox-images family ubuntu-noble-lts-amd64-prometheus). Scrape targets come from Consul;
# .58 is a source in OpenBao's, Consul's and HAProxy's rules, and in modules/vm's metrics ports (:9100,
# :2020). The data disk (/var/lib/prometheus) is a separate data VM, so it survives a `replacement` bump; the
# image creates the prometheus user as 908:908.
locals {
  # Input policy is ACCEPT (modules/vm/firewall.tf), so each port is allow-listed: ACCEPTs, then a DROP.
  # Ports: Prometheus web 9090 (TLS; Grafana PDC and the Consul health check reach it from the VM itself),
  # the step-ca http-01 responder 80, and the Consul agent's Serf LAN 8301 (tcp + udp).
  # Only IPv4 sources: the DNS record is A only.
  prometheus_firewall_rules = [
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "9090"
      source  = "192.168.23.254,192.168.26.0/24"
      comment = "Prometheus web: OPNsense (tailnet), VLAN 26 clients"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "80"
      source  = "192.168.23.51"
      comment = "ACME http-01 from the step-ca Pi"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8301"
      source  = "192.168.23.0/24"
      comment = "Consul Serf LAN (tcp): agents on VLAN 23"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "udp"
      dport   = "8301"
      source  = "192.168.23.0/24"
      comment = "Consul Serf LAN (udp): agents on VLAN 23"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "9090"
      comment = "Prometheus web: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "80"
      comment = "http-01 responder: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "8301"
      comment = "Consul Serf LAN (tcp): everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "udp"
      dport   = "8301"
      comment = "Consul Serf LAN (udp): everyone else"
    },
  ]
}

module "prometheus" {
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
  firewall_rules    = local.prometheus_firewall_rules

  cpu              = 1
  memory           = 2 * 1024
  additional_disks = [100]
  replacement      = 5

  # The application role's per-boot scripts load /etc/cloud-environment into the systemd environment
  # (01_systemd_environment.sh), where the Consul config's node_meta reads it.
  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=prometheus" >> /etc/cloud-environment
EOF
}
