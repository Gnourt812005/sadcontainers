#!/usr/bin/env bash
# SPOILER: create a trusted etcd endpoint and give the reader mismatched credentials.
set -euo pipefail

systemctl stop etcd.service 2>/dev/null || true
mkdir -p /etc/etcd/reader-pki /var/lib/config-etcd /usr/local/libexec /etc/config-reader
cd /etc/etcd/reader-pki
umask 077
openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.crt -days 3650 -subj '/CN=Configuration CA' >/dev/null 2>&1
openssl req -x509 -newkey rsa:2048 -nodes -keyout retired-ca.key -out retired-ca.crt -days 3650 -subj '/CN=Retired Services CA' >/dev/null 2>&1
cat > server.ext <<'EOT'
subjectAltName=IP:127.0.0.1,DNS:localhost
extendedKeyUsage=serverAuth
EOT
cat > client.ext <<'EOT'
extendedKeyUsage=clientAuth
EOT
for name in server reader reader-old; do
  openssl req -newkey rsa:2048 -nodes -keyout "$name.key" -out "$name.csr" -subj "/CN=$name" >/dev/null 2>&1
  ext=client.ext
  [[ $name == server || $name == reader-old ]] && ext=server.ext
  openssl x509 -req -in "$name.csr" -CA ca.crt -CAkey ca.key -CAcreateserial -out "$name.crt" -days 3650 -extfile "$ext" >/dev/null 2>&1
done
chmod 644 ca.crt retired-ca.crt server.crt reader.crt reader-old.crt

cat > /etc/systemd/system/config-etcd.service <<'EOT'
[Unit]
Description=Configuration store
After=network.target
[Service]
Type=notify
ExecStart=/usr/bin/etcd --name config-store --data-dir /var/lib/config-etcd --listen-client-urls https://127.0.0.1:12479 --advertise-client-urls https://127.0.0.1:12479 --listen-peer-urls http://127.0.0.1:12380 --initial-advertise-peer-urls http://127.0.0.1:12380 --initial-cluster config-store=http://127.0.0.1:12380 --cert-file /etc/etcd/reader-pki/server.crt --key-file /etc/etcd/reader-pki/server.key --client-cert-auth --trusted-ca-file /etc/etcd/reader-pki/ca.crt
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOT
cat > /etc/config-reader/environment <<'EOT'
ETCDCTL_API=3
ETCDCTL_ENDPOINTS=https://127.0.0.1:12479
ETCDCTL_CACERT=/etc/etcd/reader-pki/retired-ca.crt
ETCDCTL_CERT=/etc/etcd/reader-pki/reader-old.crt
ETCDCTL_KEY=/etc/etcd/reader-pki/reader-old.key
EOT
cat > /usr/local/libexec/config-reader <<'EOT'
#!/usr/bin/env bash
mkdir -p /run/config-reader
while :; do
  if etcdctl --command-timeout=2s get /settings/banner --print-value-only > /run/config-reader/banner.tmp; then
    mv /run/config-reader/banner.tmp /run/config-reader/banner
  else
    rm -f /run/config-reader/banner.tmp
  fi
  sleep 1
done
EOT
chmod 755 /usr/local/libexec/config-reader
cat > /etc/systemd/system/config-reader.service <<'EOT'
[Unit]
Description=Configuration banner reader
After=config-etcd.service
Requires=config-etcd.service
[Service]
EnvironmentFile=/etc/config-reader/environment
ExecStart=/usr/local/libexec/config-reader
Restart=always
[Install]
WantedBy=multi-user.target
EOT
systemctl daemon-reload
systemctl enable --now config-etcd.service
export ETCDCTL_API=3
for i in {1..20}; do
  if etcdctl --endpoints=https://127.0.0.1:12479 --cacert=ca.crt --cert=reader.crt --key=reader.key --command-timeout=1s put /settings/banner 'Northstar configuration ready' >/dev/null 2>&1; then
    systemctl enable --now config-reader.service
    exit 0
  fi
  sleep 0.2
done
echo 'configuration store failed to start' >&2
exit 1
