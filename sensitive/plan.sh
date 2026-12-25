#!/usr/bin/env bash
# Logs in (login.sh: password from 1Password + typed TOTP) and runs `terraform plan` in this root.
# Extra args go to terraform, e.g. ./plan.sh -target=module.openbao[\"openbao-1\"]
set -euo pipefail
cd "$(dirname "$0")"

eval "$(./login.sh)"
terraform init -lockfile=readonly -input=false >/dev/null
terraform plan "$@"
