#!/usr/bin/env bash
# SPOILER: correct the role, issue a new leaf, and deploy it with its private key.
set -euo pipefail
export VAULT_ADDR=http://127.0.0.1:8200
export VAULT_TOKEN="$(cat /root/.vault-token)"
unset VAULT_NAMESPACE
umask 077

# Retain explicit hostname restrictions while updating the permitted domain.
vault write pki/roles/documentation allowed_domains=docs.lab.test \
    allow_bare_domains=true allow_subdomains=false allow_glob_domains=false \
    allow_any_name=false allow_localhost=false enforce_hostnames=true \
    key_type=ec key_bits=256 max_ttl=72h ttl=24h >/dev/null
issued=$(mktemp)
trap 'rm -f "$issued"' EXIT
vault write -format=json pki/issue/documentation common_name=docs.lab.test ttl=24h > "$issued"
jq -er '.data.private_key' "$issued" > /etc/nginx/tls/docs.key
jq -er '.data.certificate, .data.issuing_ca' "$issued" > /etc/nginx/tls/docs.pem
chmod 600 /etc/nginx/tls/docs.key
chmod 644 /etc/nginx/tls/docs.pem
nginx -t
systemctl restart nginx.service
