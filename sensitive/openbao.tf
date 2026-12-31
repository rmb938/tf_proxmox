# OpenBao cluster (proxmox-images family ubuntu-noble-lts-amd64-openbao). Raft data lives on the data disk
# (scsi1, prevent_destroy), so a node rebuild (bump its `replacement`) keeps its data. A rebuilt node has a
# new systemd-creds host key, so its seal key must be pushed again by hand before it unseals. Rebuild one
# node at a time so raft keeps quorum.
locals {
  openbao_nodes = {
    # 3: rebuilt from the image with the node-local seal key id (proxmox-images#29), before init.
    # (2 recloned a template built from a checkout without #29.)
    # 4: pre-launch rebuild onto the current images (bootstrap #20-#22, 20G base), standbys first;
    # openbao-2 onward also gets the fixed openbao UID/GID 900 (proxmox-images#67).
    # 5: openbao-1 again, for the fixed UID/GID (its 4 was built before #67).
    # 6: openbao-1 onto the image with openbao-root-shell (proxmox-images#78).
    # 7 (openbao-1), 5 (openbao-2, openbao-3): onto the images with the current fluent-bit config
    # (ansible-bootstrap-role up to #45, proxmox-images#89). All three at once (an outage until the
    # seal keys are pushed; nothing in production uses OpenBao yet, raft data stays on the data disks).
    "openbao-1" = { ip = "192.168.23.52", replacement = 7 }
    "openbao-2" = { ip = "192.168.23.53", replacement = 5 }
    "openbao-3" = { ip = "192.168.23.54", replacement = 5 }
  }

  openbao_node_ips = join(",", [for n in local.openbao_nodes : n.ip])

  # Input policy is ACCEPT (modules/vm/firewall.tf), so each port is allow-listed: ACCEPTs, then a DROP.
  # Only IPv4 sources: the DNS records are A only.
  openbao_firewall_rules = [
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "8200"
      # HAProxy t1 (.47/.48, bao proxy direct), t2 (.49/.50), Consul servers (.55-.57), Prometheus (.58),
      # OPNsense (.254, tailnet SNAT).
      source  = "192.168.23.47,192.168.23.48,192.168.23.49,192.168.23.50,192.168.23.55,192.168.23.56,192.168.23.57,192.168.23.58,192.168.23.254"
      comment = "OpenBao API: t1, t2, Consul, Prometheus, OPNsense"
    },
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "8200"
      # Main LAN, for the userpass + TOTP admin login direct to a node (no HAProxy: it needs Consul, which
      # needs secrets written with this login). Same CIDR as the userpass token_bound_cidrs; OPNsense
      # decides which LAN devices reach InfraServers at all.
      source  = "192.168.26.0/24"
      comment = "OpenBao API: main LAN (admin login)"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8200"
      source  = local.openbao_node_ips
      comment = "OpenBao API: raft retry_join between nodes"
    },
    {
      type    = "in"
      action  = "ACCEPT"
      proto   = "tcp"
      dport   = "8201"
      source  = local.openbao_node_ips
      comment = "OpenBao cluster: nodes only"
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
      dport   = "8200"
      comment = "OpenBao API: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "8201"
      comment = "OpenBao cluster: everyone else"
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

module "openbao" {
  for_each = local.openbao_nodes

  source                = "../modules/vm"
  name                  = "${each.key}.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_openbao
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
  firewall_rules    = local.openbao_firewall_rules

  cpu              = 1
  memory           = 2 * 1024
  additional_disks = [100]
  replacement      = each.value.replacement
}
