#!/usr/bin/env bash
# SPOILER: create a leaf-only TLS deployment and a displaced working directory.
set -euo pipefail

mkdir -p /etc/docs /srv/docs/release/assets /etc/systemd/system/docs-server.service.d
cat > /srv/docs/release/assets/index.html <<'PAGE'
<!doctype html>
<html><head><title>Field Notes</title><link rel="stylesheet" href="/style.css"></head><body><h1>Field Notes</h1><p>Service documentation is available.</p></body></html>
PAGE
cat > /srv/docs/release/assets/style.css <<'CSS'
body { font-family: sans-serif; color: #24364b; }
CSS
(cd /srv/docs/release/assets && sha256sum index.html style.css > ../manifest.sha256)

# Keep the CA keys out of the deployed material; the complete issued chain is available.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
openssl ecparam -name prime256v1 -genkey -noout -out "$work/root.key"
openssl req -new -x509 -sha256 -key "$work/root.key" -out /etc/docs/root-ca.pem -days 3650 -subj '/CN=Field Notes Root CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign'
openssl ecparam -name prime256v1 -genkey -noout -out "$work/intermediate.key"
openssl req -new -key "$work/intermediate.key" -out "$work/intermediate.csr" -subj '/CN=Field Notes Issuing CA'
printf '%s\n' 'basicConstraints=critical,CA:TRUE,pathlen:0' 'keyUsage=critical,keyCertSign,cRLSign' 'subjectKeyIdentifier=hash' 'authorityKeyIdentifier=keyid,issuer' > "$work/ca.ext"
openssl x509 -req -sha256 -in "$work/intermediate.csr" -CA /etc/docs/root-ca.pem -CAkey "$work/root.key" -CAcreateserial -out /etc/docs/intermediate.pem -days 1825 -extfile "$work/ca.ext"
openssl ecparam -name prime256v1 -genkey -noout -out /etc/docs/server.key
openssl req -new -key /etc/docs/server.key -out "$work/server.csr" -subj '/CN=docs.lab'
printf '%s\n' 'basicConstraints=critical,CA:FALSE' 'keyUsage=critical,digitalSignature' 'extendedKeyUsage=serverAuth' 'subjectAltName=DNS:docs.lab' 'authorityKeyIdentifier=keyid,issuer' > "$work/server.ext"
openssl x509 -req -sha256 -in "$work/server.csr" -CA /etc/docs/intermediate.pem -CAkey "$work/intermediate.key" -CAcreateserial -out /etc/docs/leaf.pem -days 825 -extfile "$work/server.ext"
cp /etc/docs/leaf.pem /etc/docs/server.pem
chmod 600 /etc/docs/server.key
mkdir -p /var/lib/docs-server
sha256sum /etc/docs/root-ca.pem /usr/local/bin/docs-server /opt/docs/main.go > /var/lib/docs-server/installed.sha256

cat > /etc/systemd/system/docs-server.service <<'UNIT'
[Unit]
Description=Field Notes document service
After=network.target

[Service]
WorkingDirectory=/srv/docs/release
ExecStart=/usr/local/bin/docs-server
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/docs-server.service.d/runtime.conf <<'UNIT'
[Service]
WorkingDirectory=/srv/docs
UNIT
systemctl daemon-reload
systemctl enable --now docs-server.service
