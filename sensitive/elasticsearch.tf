# Elasticsearch + Kibana (proxmox-images family ubuntu-noble-lts-amd64-elasticsearch): the log store every
# host's fluent-bit writes to. ES data and Kibana's encryption keys live on the data disk (scsi1), so a
# rebuild (bump `replacement`) keeps them; the `elastic` password and Kibana's service token are on the
# root disk and are made again on first boot of a new one.
locals {
  # Input policy is ACCEPT (modules/vm/firewall.tf), so each port is allow-listed: ACCEPTs, then a DROP.
  # Only IPv4 sources: the DNS record is A only.
  elasticsearch_firewall_rules = [
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "9200"
      # Every host's fluent-bit (VMs and the step-ca Pi). Kibana reaches ES on the VM's own address, so it
      # never crosses this firewall. VLAN 26 clients use it directly for read-only log queries with an API
      # key (the `elastic` CLI on the desktop); the key's role is the limit, not this rule.
      source  = "192.168.23.0/24,192.168.26.0/24"
      comment = "Elasticsearch API: VLAN 23 + VLAN 26 clients"
    },
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "5601"
      # OPNsense (.254, tailnet SNAT) and client devices on VLAN 26.
      source  = "192.168.23.254,192.168.26.0/24"
      comment = "Kibana: OPNsense (tailnet), VLAN 26 clients"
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
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "6514"
      # fluent-bit-opnsense (proxmox-images#92): OPNsense's syslog over TLS, from its VLAN 23 address (the
      # gateway). It accepts any step-ca client cert, so this rule is what limits who can send; ipfilter stops
      # VMs from claiming .254.
      source  = "192.168.23.254"
      comment = "OPNsense syslog (TLS): OPNsense"
    },
    {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "2021"
      # fluent-bit-opnsense's metrics; the host fluent-bit's :2020 is in modules/vm.
      source  = "192.168.23.58"
      comment = "fluent-bit-opnsense metrics: Prometheus"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "9200"
      comment = "Elasticsearch API: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "5601"
      comment = "Kibana: everyone else"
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
      dport   = "6514"
      comment = "OPNsense syslog: everyone else"
    },
    {
      type    = "in"
      action  = "DROP"
      proto   = "tcp"
      dport   = "2021"
      comment = "fluent-bit-opnsense metrics: everyone else"
    },
  ]
}

module "elasticsearch" {
  source                = "../modules/vm"
  name                  = "elasticsearch.us-homelab1.hl.rmb938.me"
  image_family          = local.family_ubuntu_noble_lts_amd64_elasticsearch
  datastore_id          = local.freenas_nfs_datastore
  pool_id               = "sensitive"
  snippets_datastore_id = local.sensitive_snippets_datastore
  ssh_authorized_keys   = local.ssh_authorized_keys

  network_device_bridge = "vmbr0v23"
  ip_config_ipv4 = {
    address = "192.168.23.45/${local.vmbr0v23_cidr}"
    gateway = local.vmbr0v23_gateway
  }
  ipv6_slaac_prefix = local.vmbr0v23_ipv6_slaac_prefix
  firewall_rules    = local.elasticsearch_firewall_rules

  cpu    = 2
  memory = 16 * 1024
  # 1 TiB: ILM rolls over at 50 GB and deletes after 365 days, so a year of logs needs room. ES stops
  # writing at its flood-stage disk watermark (95%), so size this for retention, not today's volume.
  additional_disks = [1024]
  # 8: onto the image whose fluent-bit-opnsense checks OPNsense's client cert against root +
  # intermediate (proxmox-images#93; 7's image was built without it).
  replacement = 8
}
