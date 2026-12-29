#!/usr/bin/env bash
# SPOILER: provisions a constrained application pool and an obsolete upstream.
set -euo pipefail
mkdir -p /opt/ledger-report /etc/ledger-report /usr/local/libexec
cat > /opt/ledger-report/app.py <<'PY'
import json
import time


def application(environ, start_response):
    if environ['PATH_INFO'] != '/report':
        start_response('404 Not Found', [('Content-Type', 'text/plain')])
        return [b'not found\n']
    time.sleep(0.6)
    body = json.dumps({'report': 'ready', 'records': 42}, separators=(',', ':')).encode() + b'\n'
    start_response('200 OK', [('Content-Type', 'application/json'), ('Content-Length', str(len(body)))])
    return [body]
PY
cat > /etc/ledger-report/gunicorn.conf.py <<'PY'
bind = '127.0.0.1:9187'
workers = 1
worker_class = 'sync'
PY
cat > /etc/systemd/system/ledger-report.service <<'UNIT'
[Unit]
Description=Ledger reporting API
After=network.target

[Service]
WorkingDirectory=/opt/ledger-report
ExecStart=/usr/bin/gunicorn --config /etc/ledger-report/gunicorn.conf.py app:application
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
cat > /usr/local/libexec/report-test-backend <<'PY'
#!/usr/bin/python3
import socket
import threading
import time


def hold(conn):
    with conn:
        time.sleep(30)


with socket.socket() as server:
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind(('127.0.0.1', 9188))
    server.listen(128)
    while True:
        conn, _ = server.accept()
        threading.Thread(target=hold, args=(conn,), daemon=True).start()
PY
chmod 755 /usr/local/libexec/report-test-backend
cat > /etc/systemd/system/report-test-backend.service <<'UNIT'
[Unit]
Description=Report test backend
After=network.target

[Service]
ExecStart=/usr/local/libexec/report-test-backend
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/nginx/sites-available/ledger-report <<'NGINX'
upstream ledger_report {
    server 127.0.0.1:9187;
    server 127.0.0.1:9188;
}
server {
    listen 8187;
    location / {
        proxy_connect_timeout 1s;
        proxy_send_timeout 3s;
        proxy_read_timeout 3s;
        proxy_next_upstream off;
        proxy_pass http://ledger_report;
    }
}
NGINX
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/ledger-report /etc/nginx/sites-enabled/ledger-report
systemctl daemon-reload
systemctl enable --now ledger-report.service report-test-backend.service >/dev/null
systemctl restart nginx.service
# Type=simple can finish its start job before either Python listener is bound.
python3 - <<'PY'
import socket
import time

deadline = time.monotonic() + 2
for port in (9187, 9188):
    while time.monotonic() < deadline:
        try:
            with socket.create_connection(('127.0.0.1', port), timeout=0.1):
                break
        except OSError:
            time.sleep(0.05)
    else:
        raise SystemExit('report listeners did not start')
PY
