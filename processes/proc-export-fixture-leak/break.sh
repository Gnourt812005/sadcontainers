#!/usr/bin/env bash
# SPOILER: install a monitor using recorded process data and a supervisor that does not reap children.
set -euo pipefail
mkdir -p /usr/local/libexec /etc/worker-monitor /srv/worker-monitor/fixture/123
cat > /usr/local/libexec/batch-supervisor.py <<'PY'
#!/usr/bin/python3
import http.server
import subprocess
import sys
import time

if sys.argv[1:] == ['--worker']:
    time.sleep(1.2)
    sys.exit(0)

class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path not in ('/jobs/2', '/jobs/3'):
            self.send_error(404)
            return
        for _ in range(int(self.path[-1])):
            subprocess.Popen(['/usr/bin/python3', '/usr/local/libexec/batch-supervisor.py', '--worker'])
        self.send_response(202)
        self.end_headers()
        self.wfile.write(b'accepted\n')

    def log_message(self, format, *args):
        pass

http.server.HTTPServer(('127.0.0.1', 18761), Handler).serve_forever()
PY
cat > /usr/local/libexec/worker-monitor.py <<'PY'
#!/usr/bin/python3
import http.server
import json
import os
from pathlib import Path

root = Path(os.environ.get('PROC_ROOT', '/proc'))

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != '/':
            self.send_error(404)
            return
        count = 0
        for proc in root.iterdir():
            if not proc.name.isdigit():
                continue
            try:
                args = (proc / 'cmdline').read_bytes().split(b'\0')
                if args[1:3] == [b'/usr/local/libexec/batch-supervisor.py', b'--worker']:
                    count += 1
            except (FileNotFoundError, ProcessLookupError, PermissionError):
                pass
        body = json.dumps({'live_workers': count}).encode() + b'\n'
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):
        pass

http.server.HTTPServer(('127.0.0.1', 18762), Handler).serve_forever()
PY
printf '/usr/bin/python3\0/usr/local/libexec/batch-supervisor.py\0--worker\0' > /srv/worker-monitor/fixture/123/cmdline
cat > /etc/worker-monitor/environment <<'ENV'
PROC_ROOT=/srv/worker-monitor/fixture
ENV
cat > /etc/systemd/system/batch-supervisor.service <<'UNIT'
[Unit]
Description=Batch worker supervisor
[Service]
ExecStart=/usr/bin/python3 /usr/local/libexec/batch-supervisor.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/worker-monitor.service <<'UNIT'
[Unit]
Description=Worker process monitor
[Service]
EnvironmentFile=/etc/worker-monitor/environment
ExecStart=/usr/bin/python3 /usr/local/libexec/worker-monitor.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now batch-supervisor.service worker-monitor.service
