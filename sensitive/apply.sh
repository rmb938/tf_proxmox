#!/usr/bin/env bash
# Logs in (login.sh: password from 1Password + typed TOTP) and runs `terraform apply` in this root,
# which shows the plan and asks for "yes" before changing anything. Extra args go to terraform.
set -euo pipefail
cd "$(dirname "$0")"

# Snippets go over SFTP as root through Tailscale SSH, whose `check` mode needs a browser login that
# Terraform can't do. An interactive ssh first approves it (opens the login link if needed).
ssh root@freenas-pm.tailnet-047c.ts.net true

eval "$(./login.sh)"
terraform init -lockfile=readonly -input=false >/dev/null
terraform apply "$@"
