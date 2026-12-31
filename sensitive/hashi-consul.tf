# Consul servers (proxmox-images family ubuntu-noble-lts-amd64-hashi-consul). Raft data lives on the data
# disk (scsi1, formatted and mounted on /opt/consul/data by the image at boot). The image picks its OpenBao
# node from the hostname (hashi-consul-N → openbao-N), so names and IPs stay 1:1 with sensitive/openbao.tf,
# and .55-.57 are sources in OpenBao's :8200 rules. Rebuild one node at a time so raft keeps quorum.
locals {
  hashi_consul_nodes = {
    "hashi-consul-1" = { ip = "192.168.23.55", replacement = 2 }
    "hashi-consul-2" = { ip = "192.168.23.56", replacement = 1 }
    "hashi-consul-3" = { ip = "192.168.23.57", replacement = 1 }
  }

  hashi_consul_node_ips = join(",", [for n in local.hashi_consul_nodes : n.ip])

  # Every Consul agent is on VLAN 23 (the servers' serf_lan_allowed_cidrs), so RPC + Serf LAN come from it.
  hashi_consul_agent_cidr = "192.168.23.0/24"

  # Input policy is ACCEPT (modules/vm/firewall.tf), so each port is allow-listed: ACCEPTs, then a DROP.
  # Ports from the image's 00_consul.hcl: https 8501 (all addresses), grpc_tls 8503, server RPC 8300,
  # Serf LAN 8301 (tcp + udp). http, plain grpc and serf_wan are off; DNS 8600 is on 127.0.0.1 only.
  # Only IPv4 sources: the DNS records are A only.
  hashi_consul_firewall_rules = [
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "8501"
      # HAProxy t2 (.49/.50, hashi-consul.haproxy backend), OpenBao (.52-.54, consul secrets engine),
      # Prometheus (.58, metrics), OPNsense (.254, tailnet SNAT: CI's Consul provider + the desktop CLI).
      source  = "192.168.23.49,192.168.23.50,192.168.23.52,192.168.23.53,192.168.23.54,192.168.23.58,192.168.23.254"
      comment = "Consul HTTPS API: t2, OpenBao, Prometheus, OPNsense"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8300"
      source  = local.hashi_consul_agent_cidr
      comment = "Consul server RPC: agents on VLAN 23"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8301"
      source  = local.hashi_consul_agent_cidr
      comment = "Consul Serf LAN (tcp): agents on VLAN 23"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "udp"
      dport   = "8301"
      source  = local.hashi_consul_agent_cidr
      comment = "Consul Serf LAN (udp): agents on VLAN 23"
    },
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "8503"
      # Nothing outside the cluster uses the servers' gRPC today: agents' Envoys use their local agent, and
      # there are no peers or dataplanes. Open it here for a peering or dataplane setup when one exists.
      source  = local.hashi_consul_node_ips
      comment = "Consul gRPC TLS: servers only"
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
      action  = "DROP"
      proto   = "tcp"
      dport   = "8501"
      comment = "Consul HTTPS API: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "8300"
      comment = "Consul server RPC: everyone else"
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
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "8503"
      comment = "Consul gRPC TLS: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "80"
      comment = "http-01 responder: everyone else"
    },
  ]
}

module "hashi-consul" {
  for_each = local.hashi_consul_nodes

  source                = "../modules/vm"
  name                  = "${each.key}.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_hashi_consul
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "sensitive"
  snippets_datastore_id = local.sensitive_snippets_datastore
  ssh_authorized_keys   = local.ssh_authorized_keys

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "${each.value.ip}/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix
  firewall_rules    = local.hashi_consul_firewall_rules

  cpu              = 1
  memory           = 2 * 1024
  additional_disks = [100]
  replacement      = each.value.replacement

  # Same as the other families: the application role's per-boot scripts load /etc/cloud-environment into
  # the systemd environment (01_systemd_environment.sh), where the Consul config's node_meta reads it.
  cloud_config = <<-EOF
bootcmd:
  - /usr/bin/echo "CONSUL_ROLE=hashi-consul" >> /etc/cloud-environment
EOF
}
