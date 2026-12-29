#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail

name=orders.lab.internal
dir=/etc/nginx/tls

# 1. Before reloading, make sure the certificate and the key belong together.
#    Compare public keys: if they differ, the reload would fail or serve a broken pair.
cert_key=$(openssl x509 -in "$dir/orders.crt" -noout -pubkey | openssl sha256)
file_key=$(openssl pkey -in "$dir/orders.key" -pubout | openssl sha256)
[[ $cert_key == "$file_key" ]] || echo "key and certificate do not match: reissuing the certificate"

# 2. Reissue the certificate from the key on disk, keeping the same subject.
#    The key is the one nginx will use, so the new pair always matches.
openssl req -x509 -new -key "$dir/orders.key" -subj "/CN=$name" -days 365 -out "$dir/orders.crt"

# 3. Validate the config, then reload so nginx reads the new certificate.
nginx -t
systemctl reload nginx
sleep 1
