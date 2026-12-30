#!/usr/bin/env bash
# SPOILER: a shared hosts entry pins the catalog to the archive and keeps a local-only alias.
set -euo pipefail

mkdir -p /srv/cedar/{archive,current}
printf 'Cedar supply prices 2026\nCrate: 18 credits\n' > /srv/cedar/archive/prices.txt
printf 'Cedar supply prices 2027\nCrate: 21 credits\n' > /srv/cedar/current/prices.txt
printf '127.0.0.23 catalog.cedar.test\n' > /etc/cedar-dns.hosts
cat > /etc/dnsmasq.conf <<'CONF'
listen-address=127.0.0.1
bind-interfaces
no-resolv
no-hosts
addn-hosts=/etc/cedar-dns.hosts
local=/cedar.test/
CONF

# Podman mounts these files individually, so preserve their inodes.
cat >> /etc/hosts <<'HOSTS'
127.0.0.22 catalog.cedar.test printer.cedar.test
HOSTS
printf 'nameserver 127.0.0.1\noptions timeout:1 attempts:1\n' > /etc/resolv.conf
python3 - <<'PY'
from pathlib import Path
p = Path('/etc/nsswitch.conf')
lines = p.read_text().splitlines()
lines = ['hosts:          files dns' if line.startswith('hosts:') else line for line in lines]
p.write_text('\n'.join(lines) + '\n')
PY

for site in archive current; do
  address=127.0.0.22
  [[ $site != current ]] || address=127.0.0.23
  cat > "/etc/systemd/system/cedar-$site.service" <<UNIT
[Unit]
Description=Cedar $site price service
After=network.target

[Service]
ExecStart=/usr/bin/python3 -m http.server 80 --bind $address --directory /srv/cedar/$site
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
done
cat > /etc/systemd/system/cedar-dns.service <<'UNIT'
[Unit]
Description=Cedar name service
After=network.target

[Service]
ExecStart=/usr/sbin/dnsmasq --keep-in-foreground --conf-file=/etc/dnsmasq.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now cedar-dns cedar-archive cedar-current >/dev/null

for attempt in {1..15}; do
  if curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.22/prices.txt >/dev/null 2>&1 &&
     curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.23/prices.txt >/dev/null 2>&1 &&
     [[ $(dig @127.0.0.1 catalog.cedar.test A +short +time=1 +tries=1) == 127.0.0.23 ]]; then
    exit 0
  fi
  sleep 0.1
done
echo 'Price services did not become ready.' >&2
exit 1
