#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

name=orders.lab.internal
dir=/etc/nginx/tls
mkdir -p "$dir"

# Dates are computed from boot time, so the certificate is always expired by the
# time the learner looks. OpenSSL 3 lets us set the validity window directly.
nb=$(date -u -d '-400 days' +%y%m%d%H%M%SZ)
na=$(date -u -d '-30 days' +%y%m%d%H%M%SZ)

# Key A and an expired self-signed certificate made from it.
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -noenc \
  -keyout "$dir/orders.key" -out "$dir/orders.crt" \
  -subj "/CN=$name" -not_before "$nb" -not_after "$na" 2>/dev/null
chmod 600 "$dir/orders.key"

# A normal site config on a port above 1024, with the default site removed so
# nothing else listens on port 80.
cat > /etc/nginx/sites-available/orders <<'S'
server {
    listen 8443 ssl;
    server_name orders.lab.internal;

    ssl_certificate     /etc/nginx/tls/orders.crt;
    ssl_certificate_key /etc/nginx/tls/orders.key;

    location / {
        default_type text/plain;
        return 200 "orders ok\n";
    }
}
S
ln -sf /etc/nginx/sites-available/orders /etc/nginx/sites-enabled/orders
rm -f /etc/nginx/sites-enabled/default

systemctl enable --now nginx >/dev/null 2>&1
# nginx loads the certificate and key once, at start. Only after that point is
# the key file overwritten: the server keeps running with the old pair in memory,
# while the key on disk no longer belongs to the certificate.
ec_key_tmp=$(mktemp)
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:prime256v1 -out "$ec_key_tmp" 2>/dev/null
install -m 600 "$ec_key_tmp" "$dir/orders.key"
rm -f "$ec_key_tmp"
sleep 1
