#!/usr/bin/env bash
# Logs in to Proxmox with password + TOTP and prints the provider's ticket env vars. The ticket lasts
# about 2 hours. Usage, from this directory:
#
#   eval "$(./login.sh)"            # as rbelgrave@pve
#   eval "$(./login.sh user@pve)"
#
# The password comes from 1Password (`op read`, via the desktop app integration); the TOTP code is
# typed, so 1Password alone isn't enough to log in. PROXMOX_OP_REF overrides the secret reference
# (needed for any user other than rbelgrave@pve).
#
# Same two-step flow as the provider's deprecated `otp` argument: password first (the answer has
# NeedTFA=1 and a challenge ticket), then `password=totp:<code>` with `tfa-challenge=<that ticket>`.
# Secrets go to curl through process substitution (printf is a builtin), never on its command line.
set -euo pipefail

url="https://freenas-pm.tailnet-047c.ts.net:8006/api2/json/access/ticket"
user="${1:-rbelgrave@pve}"
# Vault "Private", item "freenas-pm.rmb938.me", by ID so a rename doesn't break it.
op_ref="${PROXMOX_OP_REF:-op://ovnq2ecfghrxqb5ls6pu6ufyjy/hlbkurr5ejavr3qr3sz244xi34/password}"

if ! command -v op >/dev/null; then
  echo "login.sh: the 1Password CLI (op) isn't installed" >&2
  exit 1
fi
if ! password="$(op read -n "$op_ref")"; then
  echo "login.sh: couldn't read $op_ref from 1Password (app locked, CLI integration off, or wrong reference?)" >&2
  exit 1
fi
first="$(curl -fsS "$url" \
  --data-urlencode "username=$user" \
  --data-urlencode "password@"<(printf '%s' "$password"))"
unset password

if ! jq -e '.data.NeedTFA == 1' >/dev/null <<<"$first"; then
  echo "login.sh: expected a TOTP challenge for $user; refusing a ticket without 2FA" >&2
  exit 1
fi
challenge="$(jq -er '.data.ticket' <<<"$first")"
csrf="$(jq -er '.data.CSRFPreventionToken' <<<"$first")"

read -rp "TOTP code: " otp
second="$(curl -fsS "$url" \
  -H "CSRFPreventionToken: $csrf" \
  --data-urlencode "username=$user" \
  --data-urlencode "tfa-challenge@"<(printf '%s' "$challenge") \
  --data-urlencode "password=totp:$otp")"

ticket="$(jq -er '.data.ticket' <<<"$second")"
csrf="$(jq -er '.data.CSRFPreventionToken' <<<"$second")"

# Other auth env vars would take precedence over (or conflict with) the ticket.
echo "unset PROXMOX_VE_API_TOKEN PROXMOX_VE_USERNAME PROXMOX_VE_PASSWORD PROXMOX_VE_OTP"
printf 'export PROXMOX_VE_AUTH_TICKET=%q\n' "$ticket"
printf 'export PROXMOX_VE_CSRF_PREVENTION_TOKEN=%q\n' "$csrf"
echo "login.sh: ticket for $user valid for about 2 hours" >&2
