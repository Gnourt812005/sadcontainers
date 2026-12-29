#!/usr/bin/env bash
# SPOILER: start the retired release and route nginx to its incompatible socket.
set -euo pipefail

mkdir -p /opt/dashboard/releases/{2026.11,2026.12} /run/dashboard /etc/dashboard
cat > /opt/dashboard/releases/2026.11/app.py <<'PY'
#!/usr/bin/env python3
import http.server
import os
import socketserver

with open('release.conf', encoding='utf-8') as config:
    release, socket_path = config.read().splitlines()

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = (release + '\n').encode()
        self.send_response(200)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):
        pass

if os.path.exists(socket_path):
    os.unlink(socket_path)
with socketserver.UnixStreamServer(socket_path, Handler) as server:
    os.chmod(socket_path, 0o777)
    server.serve_forever()
PY
cp /opt/dashboard/releases/2026.11/app.py /opt/dashboard/releases/2026.12/app.py
cat > /opt/dashboard/releases/2026.11/release.conf <<'CONF'
dashboard-2026.11
/run/dashboard/dashboard-old.sock
CONF
cat > /opt/dashboard/releases/2026.12/release.conf <<'CONF'
dashboard-2026.12
/run/dashboard/dashboard-2026.12.sock
CONF
cat > /etc/supervisor/conf.d/dashboard.conf <<'CONF'
[program:dashboard]
directory=/opt/dashboard/releases/2026.11
command=/usr/bin/python3 app.py
autostart=true
autorestart=true
stdout_logfile=/var/log/dashboard.log
stderr_logfile=/var/log/dashboard-error.log
CONF
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
    -keyout /etc/dashboard/tls.key -out /etc/dashboard/tls.crt \
    -days 3650 -subj '/CN=localhost' >/dev/null 2>&1
cat > /etc/nginx/conf.d/dashboard.conf <<'CONF'
server {
    listen 9447 ssl;
    server_name localhost;
    ssl_certificate /etc/dashboard/tls.crt;
    ssl_certificate_key /etc/dashboard/tls.key;
    location / {
        proxy_pass http://unix:/run/dashboard/dashboard-2026.11.sock:;
    }
}
CONF
rm -f /etc/nginx/sites-enabled/default
systemctl enable --now supervisor
systemctl restart supervisor
systemctl enable --now nginx
systemctl restart nginx
