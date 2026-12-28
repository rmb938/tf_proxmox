terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
  }

  backend "gcs" {
    bucket = "rmb-lab-tf_proxmox"
  }
}

locals {
  freenas_nfs_datastore                      = "freenas-nfs"
  ci_snippets_datastore                      = "ci-snippets"
  family_ubuntu_noble_lts_amd64_hardened     = "ubuntu-noble-lts-amd64-hardened"
  family_ubuntu_noble_lts_amd64_application  = "ubuntu-noble-lts-amd64-application"
  family_ubuntu_noble_lts_amd64_openbao      = "ubuntu-noble-lts-amd64-openbao"
  family_ubuntu_noble_lts_amd64_prometheus   = "ubuntu-noble-lts-amd64-prometheus"
  family_ubuntu_noble_lts_amd64_hashi_consul = "ubuntu-noble-lts-amd64-hashi-consul"
  family_ubuntu_noble_lts_amd64_haproxy_t1   = "ubuntu-noble-lts-amd64-haproxy-t1"
  family_ubuntu_noble_lts_amd64_haproxy_t2   = "ubuntu-noble-lts-amd64-haproxy-t2"

  vmbr0v23_cidr    = "24"
  vmbr0v23_gateway = "192.168.23.254"
  # Hurricane Electric /64 that OPNsense advertises on VLAN 23 (VMs use SLAAC EUI-64 in it).
  vmbr0v23_ipv6_slaac_prefix = "2001:470:c14c:1::/64"
}
