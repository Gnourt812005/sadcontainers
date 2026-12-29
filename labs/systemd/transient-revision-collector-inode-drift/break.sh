#!/usr/bin/env bash
# SPOILER: transient snapshots, a pinned descriptor, and a retired output override hide updates.
set -euo pipefail
mkdir -p /opt/delivery /var/lib/revision-publisher /var/lib/delivery-dashboard /var/lib/delivery-archive
cat > /opt/delivery/publisher.py <<'PY'
#!/usr/bin/python3
import json
import os
import secrets
import socket
import threading
import time
from pathlib import Path

runtime = Path('/run/revision-publisher')
state = Path('/var/lib/revision-publisher/latest.json')
runtime.mkdir(parents=True, exist_ok=True)
endpoint = runtime / 'feed.sock'
endpoint.unlink(missing_ok=True)
listener = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
listener.bind(str(endpoint))
os.chmod(endpoint, 0o666)
listener.listen(16)
lock = threading.Lock()
clients = []
history = []

def accept_clients():
    while True:
        client, _ = listener.accept()
        client.settimeout(0.05)
        with lock:
            try:
                # Recovery delivers the latest record before retained history.
                for record in reversed(history):
                    client.sendall(json.dumps(record).encode() + b'\n')
                clients.append(client)
            except OSError:
                client.close()

threading.Thread(target=accept_clients, daemon=True).start()
revision = json.loads(state.read_text())['revision'] if state.exists() else 0
while True:
    revision += 1
    record = {'revision': revision, 'delivery': secrets.token_hex(12)}
    data = json.dumps(record) + '\n'
    temporary = state.with_suffix('.tmp')
    temporary.write_text(data)
    temporary.replace(state)
    temporary = runtime / 'current.tmp'
    temporary.write_text(data)
    temporary.replace(runtime / 'current.json')
    with lock:
        history.append(record)
        history[:] = history[-8:]
        for client in clients[:]:
            try:
                client.sendall(data.encode())
            except OSError:
                clients.remove(client)
                client.close()
    time.sleep(0.06)
    (runtime / 'current.json').unlink(missing_ok=True)
    time.sleep(0.24)
PY
cat > /opt/delivery/collector.py <<'PY'
#!/usr/bin/python3
import http.server
import json
import os
import signal
import sys
import time
from pathlib import Path

if '--http' in sys.argv:
    class Dashboard(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            try:
                data = Path('/var/lib/delivery-dashboard/current.json').read_bytes()
                self.send_response(200)
                self.send_header('Content-Type', 'application/json')
                self.end_headers()
                self.wfile.write(data)
            except OSError:
                self.send_error(503)
        def log_message(self, *args):
            pass
    http.server.ThreadingHTTPServer(('127.0.0.1', 9276), Dashboard).serve_forever()
else:
    output = Path(os.environ.get('OUTPUT_DIR', '/var/lib/delivery-dashboard'))
    output.mkdir(parents=True, exist_ok=True)
    descriptor = None
    def sample(*args):
        global descriptor
        try:
            if descriptor is None:
                descriptor = open('/run/revision-publisher/current.json')
            descriptor.seek(0)
            record = json.load(descriptor)
            temporary = output / 'current.tmp'
            temporary.write_text(json.dumps(record) + '\n')
            temporary.replace(output / 'current.json')
        except (OSError, ValueError):
            pass
    signal.signal(signal.SIGUSR1, sample)
    while True:
        time.sleep(3600)
PY
cat > /opt/delivery/README.md <<'DOC'
Delivery dashboard operations
=============================
revision-publisher.service publishes a JSON object every 300 ms. Its revision
number is persistent and increasing; delivery is an opaque identifier.
/run/revision-publisher/current.json is visible for 60 ms per publication.
/var/lib/revision-publisher/latest.json is the publisher's durable checkpoint.

The Unix stream socket /run/revision-publisher/feed.sock accepts subscribers
without a request. Each newline is a complete JSON object with revision and
delivery fields. On connection, up to eight retained objects are replayed,
newest first; subsequent publications arrive in increasing order. Delivery can
repeat across connections. EOF or connection failure requires reconnection.

revision-collector.service maintains a dashboard snapshot. SIGUSR1 requests a
file sample; revision-sample.timer schedules revision-sample.service.
OUTPUT_DIR selects the collector destination. Snapshot readers require atomic
replacement. delivery-dashboard.service reads
/var/lib/delivery-dashboard/current.json for HTTP requests on 127.0.0.1:9276.

Programs live in /opt/delivery. Unit configuration lives under /etc/systemd/system.
Keep the publisher program, its persistent checkpoint, and its cadence intact.
DOC
cat > /etc/systemd/system/revision-publisher.service <<'UNIT'
[Unit]
Description=Delivery revision publisher
[Service]
ExecStart=/usr/bin/python3 /opt/delivery/publisher.py
Restart=always
RestartSec=0.1
RuntimeDirectory=revision-publisher
[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/revision-collector.service <<'UNIT'
[Unit]
Description=Delivery revision collector
After=revision-publisher.service
[Service]
Environment=OUTPUT_DIR=/var/lib/delivery-dashboard
ExecStart=/usr/bin/python3 /opt/delivery/collector.py
Restart=always
RestartSec=0.1
[Install]
WantedBy=multi-user.target
UNIT
mkdir -p /etc/systemd/system/revision-collector.service.d
cat > /etc/systemd/system/revision-collector.service.d/environment.conf <<'UNIT'
[Service]
Environment=OUTPUT_DIR=/var/lib/delivery-archive
UNIT
cat > /etc/systemd/system/delivery-dashboard.service <<'UNIT'
[Unit]
Description=Delivery dashboard HTTP server
[Service]
ExecStart=/usr/bin/python3 /opt/delivery/collector.py --http
Restart=always
RestartSec=0.1
[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/revision-sample.service <<'UNIT'
[Unit]
Description=Request a delivery snapshot
[Service]
Type=oneshot
ExecStart=/usr/bin/systemctl kill --kill-whom=main --signal=USR1 revision-collector.service
UNIT
cat > /etc/systemd/system/revision-sample.timer <<'UNIT'
[Unit]
Description=Delivery snapshot schedule
[Timer]
OnBootSec=1
OnUnitActiveSec=2
AccuracySec=100ms
[Install]
WantedBy=timers.target
UNIT
printf '%s\n' '{"revision":0,"delivery":"initializing"}' > /var/lib/delivery-dashboard/current.json
systemctl daemon-reload
systemctl enable --now revision-publisher.service revision-collector.service delivery-dashboard.service revision-sample.timer
# Let Python install its signal handler before requesting the initial sample.
sleep 0.15
# Pin a real initial inode even when the first scheduled sample misses the window.
for attempt in {1..100}; do
    if [[ -f /run/revision-publisher/current.json ]]; then
        systemctl kill --kill-whom=main --signal=USR1 revision-collector.service
        sleep 0.02
        [[ -f /var/lib/delivery-archive/current.json ]] && break
    fi
    sleep 0.02
done
