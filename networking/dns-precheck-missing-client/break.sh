#!/usr/bin/env bash
# SPOILER: remove the DNS client and configure a stale upstream port.
set -euo pipefail

mkdir -p /etc/harbor-dns /usr/local/libexec /srv/harbor-dashboard
cat > /etc/harbor-dns/authority.conf <<'CONF'
port=1054
listen-address=127.0.0.1
bind-interfaces
no-resolv
no-hosts
address=/api.harbor.test/192.0.2.42
CONF
cat > /etc/harbor-dns/resolver.conf <<'CONF'
port=1053
listen-address=127.0.0.1
bind-interfaces
no-resolv
no-hosts
server=/harbor.test/127.0.0.1#1055
CONF
cat > /usr/local/libexec/harbor-precheck <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
answer=$(dig @127.0.0.1 -p 1053 api.harbor.test A +short +time=1 +tries=1)
[[ "$answer" == "192.0.2.42" ]]
SCRIPT
chmod 755 /usr/local/libexec/harbor-precheck
printf 'harbor-dashboard-ready\n' > /srv/harbor-dashboard/index.html
cat > /etc/systemd/system/harbor-authority.service <<'UNIT'
[Unit]
Description=Harbor authoritative DNS

[Service]
ExecStart=/usr/sbin/dnsmasq --keep-in-foreground --conf-file=/etc/harbor-dns/authority.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/harbor-resolver.service <<'UNIT'
[Unit]
Description=Harbor DNS resolver
After=harbor-authority.service

[Service]
ExecStart=/usr/sbin/dnsmasq --keep-in-foreground --conf-file=/etc/harbor-dns/resolver.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/harbor-dashboard.service <<'UNIT'
[Unit]
Description=Harbor dashboard
After=harbor-resolver.service
Requires=harbor-resolver.service

[Service]
ExecStartPre=/usr/local/libexec/harbor-precheck
ExecStart=/bin/busybox httpd -f -p 127.0.0.1:8641 -h /srv/harbor-dashboard
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT
# Keep the downloaded package and its dependencies available offline.
dpkg -r bind9-dnsutils
systemctl daemon-reload
systemctl enable --now harbor-authority.service harbor-resolver.service
systemctl enable harbor-dashboard.service
systemctl start harbor-dashboard.service || true
