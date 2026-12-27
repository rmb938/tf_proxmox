# VMs in pool `sensitive`, applied from the desktop only (see README "Sensitive root"). CI never runs this
# root: its token has no rights on pool `sensitive`, and the state bucket has no IAM bindings for CI.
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
    bucket = "rmb-lab-tf_proxmox-sensitive"
  }
}

# Auth is a short-lived ticket for a person's account, from `login.sh` (PROXMOX_VE_AUTH_TICKET and
# PROXMOX_VE_CSRF_PREVENTION_TOKEN). No long-lived API token exists for this root.
provider "proxmox" {
  endpoint      = "https://freenas-pm.tailnet-047c.ts.net:8006"
  random_vm_ids = true

  # Snippets are written over SFTP as root into `sensitive-snippets`. Tailscale SSH decides who gets in
  # (it ignores keys); its `check` mode needs one `ssh root@...` by hand first.
  ssh {
    agent    = true
    username = "root"

    node {
      name    = "freenas-pm"
      address = "freenas-pm.tailnet-047c.ts.net"
    }
  }
}

locals {
  freenas_nfs_datastore                       = "freenas-nfs"
  sensitive_snippets_datastore                = "sensitive-snippets"
  family_ubuntu_noble_lts_amd64_openbao       = "ubuntu-noble-lts-amd64-openbao"
  family_ubuntu_noble_lts_amd64_elasticsearch = "ubuntu-noble-lts-amd64-elasticsearch"
  family_ubuntu_noble_lts_amd64_hashi_consul  = "ubuntu-noble-lts-amd64-hashi-consul"

  vmbr0v23_cidr              = "24"
  vmbr0v23_gateway           = "192.168.23.254"
  vmbr0v23_ipv6_slaac_prefix = "2001:470:c14c:1::/64"

  # Only the desktop's key: these VMs hold secrets, so no other machine gets SSH as `ubuntu`.
  ssh_authorized_keys = [
    # Linux Desktop (1Password "Linux Desktop SSH 2026")
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA6U4hEpn8AyeL1Gr+kHLTcsoHHKuKwRpMEy3vHJjA4g",
  ]
}
