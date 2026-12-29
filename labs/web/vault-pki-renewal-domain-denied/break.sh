#!/usr/bin/env bash
# SPOILER: an expired nginx leaf and a stale Vault domain allowlist block renewal.
set -euo pipefail
export VAULT_ADDR=http://127.0.0.1:8200
unset VAULT_TOKEN VAULT_NAMESPACE
umask 077

install -d /etc/vault.d /etc/docs /etc/nginx/tls /srv/docs /var/lib/docs-baseline
if ! id vault >/dev/null 2>&1; then
    useradd --system --home-dir /var/lib/vault --shell /usr/sbin/nologin vault
fi
install -d -o vault -g vault /var/lib/vault
cat > /etc/vault.d/server.hcl <<'EOF'
ui = true
disable_mlock = true
api_addr = "http://127.0.0.1:8200"
storage "file" {
  path = "/var/lib/vault"
}
listener "tcp" {
  address = "127.0.0.1:8200"
  tls_disable = true
}
EOF
chmod 644 /etc/vault.d/server.hcl
cat > /etc/systemd/system/vault.service <<'EOF'
[Unit]
Description=Local certificate authority
After=network.target

[Service]
User=vault
Group=vault
ExecStart=/usr/local/bin/vault server -config=/etc/vault.d/server.hcl
Restart=on-failure
RestartSec=1

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now vault.service
ready=false
for _ in {1..20}; do
    if curl --noproxy '*' -s --max-time 0.2 "$VAULT_ADDR/v1/sys/health" | jq -e 'has("initialized")' >/dev/null; then
        ready=true
        break
    fi
    sleep 0.1
done
$ready || { echo 'Vault did not start'; exit 1; }
vault operator init -key-shares=1 -key-threshold=1 -format=json > /etc/docs/initialization.json
vault operator unseal "$(jq -r '.unseal_keys_b64[0]' /etc/docs/initialization.json)" >/dev/null
jq -r '.root_token' /etc/docs/initialization.json > /root/.vault-token
cat > /etc/docs/maintenance.env <<'EOF'
VAULT_ADDR=http://127.0.0.1:8200
VAULT_TOKEN_FILE=/root/.vault-token
PKI_MOUNT=pki
PKI_ROLE=documentation
EOF
cat > /etc/profile.d/docs-vault.sh <<'EOF'
export VAULT_ADDR=http://127.0.0.1:8200
EOF
vault secrets enable pki >/dev/null
vault secrets tune -max-lease-ttl=87600h pki >/dev/null
vault write -format=json pki/root/generate/exported \
    common_name='Documentation Lab Authority' ttl=87600h key_type=ec key_bits=256 > /etc/docs/bootstrap.json
jq -r '.data.certificate' /etc/docs/bootstrap.json > /etc/docs/ca.pem
jq -r '.data.private_key' /etc/docs/bootstrap.json > /etc/docs/bootstrap.key
cp /etc/docs/ca.pem /var/lib/docs-baseline/ca.pem
vault write pki/roles/documentation allowed_domains=archive.lab.test \
    allow_bare_domains=true allow_subdomains=false allow_glob_domains=false \
    allow_any_name=false allow_localhost=false enforce_hostnames=true \
    key_type=ec key_bits=256 max_ttl=72h ttl=24h >/dev/null

# Fixed past dates avoid changing the container clock or waiting for expiry.
openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
    -keyout /etc/nginx/tls/docs.key -out /etc/docs/docs.csr \
    -subj /CN=docs.lab.test >/dev/null 2>&1
touch /etc/docs/index
printf '1000\n' > /etc/docs/serial
cat > /etc/docs/bootstrap.cnf <<'EOF'
[ca]
default_ca = issuer
[issuer]
database = /etc/docs/index
serial = /etc/docs/serial
new_certs_dir = /etc/docs
certificate = /etc/docs/ca.pem
private_key = /etc/docs/bootstrap.key
default_md = sha256
policy = names
x509_extensions = server
[names]
commonName = supplied
[server]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = serverAuth
subjectAltName = DNS:docs.lab.test
EOF
openssl ca -batch -notext -config /etc/docs/bootstrap.cnf \
    -in /etc/docs/docs.csr -out /etc/nginx/tls/docs.pem \
    -startdate 20200101000000Z -enddate 20200102000000Z >/dev/null 2>&1
rm /etc/docs/bootstrap.key /etc/docs/bootstrap.json /etc/docs/bootstrap.cnf
printf '%s\n' '<!doctype html><title>Operations handbook</title><h1>Operations handbook</h1><p>Documentation revision 17 is ready.</p>' > /srv/docs/index.html
cp /srv/docs/index.html /var/lib/docs-baseline/index.html
chmod 755 /srv/docs
chmod 644 /srv/docs/index.html /etc/docs/ca.pem /etc/nginx/tls/docs.pem
rm -f /etc/nginx/sites-enabled/default
cat > /etc/nginx/sites-available/documentation <<'EOF'
server {
    listen 9463 ssl;
    server_name docs.lab.test;
    ssl_certificate /etc/nginx/tls/docs.pem;
    ssl_certificate_key /etc/nginx/tls/docs.key;
    root /srv/docs;
    index index.html;
}
EOF
ln -sf /etc/nginx/sites-available/documentation /etc/nginx/sites-enabled/documentation
nginx -t
systemctl enable nginx.service >/dev/null
systemctl restart nginx.service
