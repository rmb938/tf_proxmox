# HAProxy t2 (proxmox-images family ubuntu-noble-lts-amd64-haproxy-t2): TLS termination + host routing
# behind t1. t1 (.47/.48, VIP .46) forwards :80/:443 with the PROXY protocol (`accept-proxy`), so t2 trusts
# the client address in that header: only t1 may reach those ports. The image picks its OpenBao node from
# the hostname (haproxy-t2-N → openbao-N), so keep the names 1:1 with sensitive/openbao.tf; .49/.50 are
# sources in OpenBao's and Consul's rules.
locals {
  haproxy_t2_nodes = {
    "haproxy-t2-1" = { ip = "192.168.23.49", replacement = 1 }
    "haproxy-t2-2" = { ip = "192.168.23.50", replacement = 1 }
  }

  # Input policy is ACCEPT (modules/vm/firewall.tf), so each port is allow-listed: ACCEPTs, then a DROP.
  # Ports from the image's haproxy.cfg.ctmpl: http 80 + https 443 (accept-proxy), stats 8404, prometheus
  # 8405; plus the Consul agent's Serf LAN 8301 (tcp + udp).
  # Only IPv4 sources: the DNS records are A only.
  haproxy_t2_firewall_rules = [
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "80"
      source  = "192.168.23.47,192.168.23.48,192.168.23.51"
      comment = "HTTP (PROXY protocol) from t1; ACME http-01 from the step-ca Pi"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "443"
      source  = "192.168.23.47,192.168.23.48"
      comment = "HTTPS (PROXY protocol) from t1"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8404"
      source  = "192.168.23.254,192.168.26.0/24"
      comment = "HAProxy stats page: OPNsense (tailnet), VLAN 26 clients"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8405"
      source  = "192.168.23.58"
      comment = "HAProxy metrics: Prometheus"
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
      dport   = "80"
      comment = "HTTP: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "443"
      comment = "HTTPS: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "8404"
      comment = "HAProxy stats page: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "8405"
      comment = "HAProxy metrics: everyone else"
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

module "haproxy-t2" {
  for_each = local.haproxy_t2_nodes

  source                = "./modules/vm"
  name                  = "${each.key}.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_haproxy_t2
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "general"
  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "${each.value.ip}/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix
  firewall_rules    = local.haproxy_t2_firewall_rules

  cpu         = 1
  memory      = 2 * 1024
  replacement = each.value.replacement

  # The application role's per-boot scripts load /etc/cloud-environment into the systemd environment
  # (01_systemd_environment.sh), where the Consul config's node_meta reads it.
  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=haproxy-t2" >> /etc/cloud-environment
EOF
}
