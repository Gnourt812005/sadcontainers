#!/usr/bin/env bash
# SPOILER: route nginx around the adapter and set its delay to zero.
set -euo pipefail

install -d /opt/preview /etc/preview
cat > /opt/preview/renderer.py <<'PY'
#!/usr/bin/python3
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs

class Renderer(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if url.path != '/preview':
            self.send_error(404)
            return
        token = parse_qs(url.query).get('token', [''])[0]
        body = ('Document preview: quarterly briefing\nRequest: ' + token + '\n').encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

ThreadingHTTPServer(('127.0.0.1', 8539), Renderer).serve_forever()
PY
cat > /opt/preview/adapter.py <<'PY'
#!/usr/bin/python3
import os
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.request import build_opener, ProxyHandler

opener = build_opener(ProxyHandler({}))

class Adapter(BaseHTTPRequestHandler):
    def do_GET(self):
        time.sleep(float(os.environ.get('PREVIEW_DELAY', '1.6')))
        with opener.open('http://127.0.0.1:8539' + self.path, timeout=3) as response:
            body = response.read()
            self.send_response(response.status)
            self.send_header('Content-Type', response.headers['Content-Type'])
            self.send_header('Content-Length', str(len(body)))
            self.send_header('X-Preview-Adapter', 'preview-delay')
            self.end_headers()
            self.wfile.write(body)

ThreadingHTTPServer(('127.0.0.1', 8540), Adapter).serve_forever()
PY
cat > /etc/preview/adapter.env <<'ENV'
PREVIEW_DELAY=0
ENV
cat > /etc/systemd/system/preview-renderer.service <<'UNIT'
[Unit]
Description=Document preview renderer
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/preview/renderer.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/preview-adapter.service <<'UNIT'
[Unit]
Description=Document preview adapter
After=network.target preview-renderer.service

[Service]
EnvironmentFile=/etc/preview/adapter.env
ExecStart=/usr/bin/python3 /opt/preview/adapter.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/nginx/sites-available/preview <<'NGINX'
server {
    listen 8538;
    server_name _;

    location /preview {
        proxy_pass http://127.0.0.1:8539;
    }
}
NGINX
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/preview /etc/nginx/sites-enabled/preview
systemctl daemon-reload
systemctl enable --now preview-renderer.service preview-adapter.service
systemctl enable nginx.service
systemctl restart nginx.service
