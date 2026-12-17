# tf_proxmox
Terraform to manage proxmox

## Setup

1. Create user and API token in the proxmox UI and give it `PVEAdmin` permissions
1. Create a second, read-only API token for PR plans (privilege-separated, `PVEAuditor` on `/`)
    ```bash
    pveum user token add <ci-user>@pve plan --privsep 1
    pveum acl modify / --tokens '<ci-user>@pve!plan' --roles PVEAuditor
    ```
1. GitHub secrets
    - Repository secrets (any branch): `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET`, and `PROXMOX_VE_API_TOKEN` set to
      the read-only token.
    - Environment `apply` (deployment branches: `main` only, no reviewer): `PROXMOX_VE_API_TOKEN` set to the
      `PVEAdmin` token, and `PROXMOX_VE_SSH_PRIVATE_KEY`. Environment secrets override repository secrets with the
      same name, so only the apply job on `main` sees them.
1. Install and Start Tailscale
    ```bash
    curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg | tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
    curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list | tee /etc/apt/sources.list.d/tailscale.list
    apt-get update
    apt-get install tailscale sudo
    tailscale up --ssh --advertise-tags "tag:servers,tag:proxmox"
    ```
    CI reaches the host at `freenas-pm.tailnet-047c.ts.net` (API on `:8006`, Tailscale SSH as `githubActions`).
    The UI cert comes from step-ca through Proxmox's built-in ACME client.
1. Create a user for terraform to ssh
    ```bash
    useradd -m githubActions
    chsh -s /bin/bash githubActions
    ```
1. Use `visudo -f /etc/sudoers.d/githubActions` to give it the following permissions
    ```bash
    githubActions ALL=(root) NOPASSWD: /sbin/pvesm
    githubActions ALL=(root) NOPASSWD: /sbin/qm
    githubActions ALL=(root) NOPASSWD: /usr/bin/tee /var/lib/vz/*
    githubActions ALL=(root) NOPASSWD: /usr/bin/tee /mnt/pve/*
    ```