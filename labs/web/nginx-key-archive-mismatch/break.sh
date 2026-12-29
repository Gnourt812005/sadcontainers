#!/usr/bin/env bash
# SPOILER: creates an expired certificate and points nginx at an unrelated key.
set -euo pipefail

pki=/srv/docs-pki
mkdir -p "$pki"/{archive,ca/newcerts,issued} /var/www/docs
chmod 700 "$pki/ca"
touch "$pki/ca/index.txt"
printf "unique_subject = no\n" > "$pki/ca/index.txt.attr"
printf '1000\n' > "$pki/ca/serial"
cat > "$pki/ca/openssl.cnf" <<'CONFIG'
[ ca ]
default_ca = lab_ca
[ lab_ca ]
dir = /srv/docs-pki/ca
database = $dir/index.txt
new_certs_dir = $dir/newcerts
certificate = $dir/ca.crt
private_key = $dir/ca.key
serial = $dir/serial
default_md = sha256
default_days = 365
policy = site_policy
copy_extensions = copy
unique_subject = no
[ site_policy ]
commonName = supplied
CONFIG
openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
  -subj '/CN=Documentation Lab CA' -keyout "$pki/ca/ca.key" -out "$pki/ca/ca.crt" >/dev/null 2>&1
# The archive mixes PKCS#8 and traditional PEM encodings and misleading names.
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$pki/archive/retired-service.pem" >/dev/null 2>&1
openssl genrsa -traditional -out "$pki/archive/docs-current.key" 2048 >/dev/null 2>&1
openssl pkey -in "$pki/archive/retired-service.pem" -pubout -out "$pki/site-public.pem"
openssl req -new -key "$pki/archive/retired-service.pem" -subj '/CN=docs.lab.test' \
  -addext 'subjectAltName=DNS:docs.lab.test' -out "$pki/issued/docs.csr"
openssl ca -batch -config "$pki/ca/openssl.cnf" -startdate 20200101000000Z \
  -enddate 20210101000000Z -in "$pki/issued/docs.csr" -out "$pki/issued/docs.crt" >/dev/null 2>&1
chmod 600 "$pki"/archive/* "$pki/ca/ca.key"
cat > /var/www/docs/index.html <<'HTML'
<!doctype html>
<html><head><title>Field documentation</title></head><body><h1>Field documentation</h1><p>Operations guide is available.</p></body></html>
HTML
cat > /etc/nginx/sites-available/docs <<'CONFIG'
server {
    listen 9453 ssl;
    server_name docs.lab.test;
    ssl_certificate /srv/docs-pki/issued/docs.crt;
    ssl_certificate_key /srv/docs-pki/archive/docs-current.key;
    root /var/www/docs;
    index index.html;
}
CONFIG
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/docs /etc/nginx/sites-enabled/docs
systemctl enable nginx >/dev/null
systemctl restart nginx >/dev/null 2>&1 || true
