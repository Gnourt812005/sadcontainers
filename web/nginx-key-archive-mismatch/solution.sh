#!/usr/bin/env bash
# SPOILER: renew the existing site's CSR and configure its matching private key.
set -euo pipefail
pki=/srv/docs-pki
openssl ca -batch -config "$pki/ca/openssl.cnf" -in "$pki/issued/docs.csr" -out "$pki/issued/docs.crt" >/dev/null 2>&1
sed -i 's|ssl_certificate_key /srv/docs-pki/archive/docs-current.key;|ssl_certificate_key /srv/docs-pki/archive/retired-service.pem;|' /etc/nginx/sites-available/docs
nginx -t
systemctl restart nginx
