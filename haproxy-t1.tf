# HAProxy t1 (proxmox-images family ubuntu-noble-lts-amd64-haproxy-t1): layer-4 entry point. keepalived holds
# the VIP .46 (VRRP vrid 51, haproxy-t1-1 starts as MASTER) and HAProxy forwards :80/:443 to the t2 nodes it
# finds in Consul (haproxy-t2-http/-https) with the PROXY protocol. The image picks its OpenBao node from the
# hostname (haproxy-t1-N → openbao-N), so keep the names 1:1 with sensitive/openbao.tf; .47/.48 are sources
# in OpenBao's and t2's rules.
locals {
  haproxy_t1_vip = "192.168.23.46"

  haproxy_t1_nodes = {
    "haproxy-t1-1" = { ip = "192.168.23.47", replacement = 2 }
    "haproxy-t1-2" = { ip = "192.168.23.48", replacement = 2 }
  }

  # Input policy is ACCEPT (modules/vm/firewall.tf), so each port is allow-listed: ACCEPTs, then a DROP.
  # :80/:443 are the public entry point (VIP and node addresses), so they stay open. Ports from the image's
  # haproxy.cfg.ctmpl: stats 8404, prometheus 8405 (both refuse the VIP); plus the Consul agent's Serf LAN 8301
  # (tcp + udp). No proto-wide DROP: keepalived's VRRP (proto 112, multicast) must pass.
  # Only IPv4 sources: the DNS records are A only.
  haproxy_t1_firewall_rules = [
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

module "haproxy-t1" {
  for_each = local.haproxy_t1_nodes

  source                = "./modules/vm"
  name                  = "${each.key}.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_haproxy_t1
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "general"
  snippets_datastore_id = local.ci_snippets_datastore

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "${each.value.ip}/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix
  # keepalived moves the VIP between the nodes, so both may send from it.
  ipfilter_extra_ipv4 = [local.haproxy_t1_vip]
  firewall_rules      = local.haproxy_t1_firewall_rules

  cpu         = 1
  memory      = 2 * 1024
  replacement = each.value.replacement

  # The application role's per-boot scripts load /etc/cloud-environment into the systemd environment
  # (01_systemd_environment.sh), where the Consul config's node_meta and the consul-template HAProxy and
  # keepalived configs read it.
  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=haproxy-t1" >> /etc/cloud-environment
  - /usr/bin/echo "HAPROXY_HTTP_BACKEND_CONSUL_SERVICE=haproxy-t2-http" >> /etc/cloud-environment
  - /usr/bin/echo "HAPROXY_HTTPS_BACKEND_CONSUL_SERVICE=haproxy-t2-https" >> /etc/cloud-environment
  - /usr/bin/echo "VIP_ROUTER_ID=51" >> /etc/cloud-environment
  - /usr/bin/echo "VIP_ADDRESS=${local.haproxy_t1_vip}/${local.vmbr0v23_cidr}" >> /etc/cloud-environment
EOF
}
