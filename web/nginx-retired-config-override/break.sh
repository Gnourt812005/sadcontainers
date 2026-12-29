#!/usr/bin/env bash
# SPOILER: points the service at a retired configuration and blocks site traversal.
set -euo pipefail

mkdir -p /srv/helpdesk/public /srv/helpdesk/private /etc/systemd/system/nginx.service.d
cat > /srv/helpdesk/public/index.html <<'PAGE'
<!doctype html>
<html><body><h1>Help desk</h1><p>Contact the service team for assistance.</p></body></html>
PAGE
cat > /srv/helpdesk/private/notes.txt <<'NOTES'
Internal help desk notes.
NOTES
chown -R root:root /srv/helpdesk
chmod 750 /srv/helpdesk
chmod 755 /srv/helpdesk/public
chmod 644 /srv/helpdesk/public/index.html
chmod 700 /srv/helpdesk/private
chmod 600 /srv/helpdesk/private/notes.txt

cat > /etc/nginx/sites-available/helpdesk <<'CONFIG'
server {
    listen 8491 default_server;
    server_name _;
    root /srv/helpdesk/public;
    index index.html;
}
CONFIG
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/helpdesk /etc/nginx/sites-enabled/helpdesk

# The old deployment selected its configuration through a unit override.
cat > /etc/systemd/system/nginx.service.d/release.conf <<'CONFIG'
[Service]
ExecStart=
ExecStart=/usr/sbin/nginx -c /srv/releases/helpdesk-old/nginx.conf
CONFIG
systemctl daemon-reload
systemctl enable nginx >/dev/null
systemctl restart nginx >/dev/null 2>&1 || true
