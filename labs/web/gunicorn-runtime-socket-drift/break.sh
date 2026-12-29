#!/usr/bin/env bash
# SPOILER: configure mismatched socket paths and restrict runtime directory traversal.
set -euo pipefail

useradd --system --no-create-home --shell /usr/sbin/nologin shipment
install -d -m 755 /srv/shipment
cat > /srv/shipment/app.py <<'PY'
def application(environ, start_response):
    if environ.get("PATH_INFO") != "/shipments":
        start_response("404 Not Found", [("Content-Type", "text/plain")])
        return [b"not found\n"]
    body = b'{"shipments":[{"id":"SHP-104","status":"ready"},{"id":"SHP-219","status":"in-transit"}]}\n'
    start_response("200 OK", [("Content-Type", "application/json"), ("Content-Length", str(len(body)))])
    return [body]
PY
cat > /etc/systemd/system/shipment-api.service <<'UNIT'
[Unit]
Description=Shipment API
After=network.target

[Service]
User=shipment
Group=www-data
WorkingDirectory=/srv/shipment
RuntimeDirectory=shipment
RuntimeDirectoryMode=0700
UMask=0007
ExecStart=/usr/bin/gunicorn --workers 2 --bind unix:/run/shipment/api.sock app:application
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/nginx/sites-available/shipment <<'NGINX'
server {
    listen 8527;
    server_name _;
    location / {
        proxy_pass http://unix:/run/shipment-api/api.sock:;
        proxy_set_header Host $host;
    }
}
NGINX
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/shipment /etc/nginx/sites-enabled/shipment
systemctl daemon-reload
systemctl enable --now shipment-api.service
systemctl enable nginx.service
systemctl restart nginx.service
