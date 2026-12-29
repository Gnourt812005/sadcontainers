#!/usr/bin/env bash
# SPOILER: builds the certificate inventory. Runs as root inside the lab via stdin.
# Expiry dates are relative to boot, so the scenario never goes stale.
set -euo pipefail

inbox=/srv/certs/inbox
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$inbox" /var/lib/cert-audit

# mkcert OUT DAYS: self-signed EC certificate that expires DAYS from now (may be negative).
# Start date is set 400 days back, so only the end date decides validity.
mkcert() {
  local out=$1 days=$2
  local nb na
  nb=$(date -u -d '-400 days' +%Y%m%d%H%M%SZ)
  na=$(date -u -d "$days days" +%Y%m%d%H%M%SZ)
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
    -keyout "$work/key.pem" -out "$out" -subj "/CN=$(basename "$out")" \
    -not_before "$nb" -not_after "$na"
}

mkcert "$inbox/api-gateway.crt" -6      # already expired: must be listed
mkcert "$inbox/mail-relay.cer" 9        # inside the window
mkcert "$inbox/metrics.pem" 15          # inside the window
mkcert "$inbox/legacy-ldap.pem" 35      # outside the window
mkcert "$inbox/web-frontend.pem" 120    # healthy

# A bundle: the server's own certificate first, then an intermediate that has expired.
# Only the first certificate decides the file's expiry, so this one is NOT listed.
mkcert "$work/leaf.pem" 200
mkcert "$work/intermediate.pem" -4
cat "$work/leaf.pem" "$work/intermediate.pem" > "$inbox/partner-bundle.pem"

# Non-certificate files that sit in the same inventory directory.
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:prime256v1 -out "$inbox/deploy-key.pem"
printf 'Inventory moved from the old wiki.\nRenew before the change window.\n' > "$inbox/README.txt"

chmod 0644 "$inbox"/*

# Record hashes so check.sh can tell the inventory was not edited to fit the answer.
(cd / && sha256sum srv/certs/inbox/* > /var/lib/cert-audit/manifest.sha256)
