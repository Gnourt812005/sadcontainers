#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

mkdir -p /srv/status /etc/status-page /opt/ledger
echo "<h1>status: all systems nominal</h1>" > /srv/status/index.html

# The status page's port lives in an env file that its unit reads.
# The unit runs with Restart=always, so killing its process only brings it back.
cat > /etc/status-page/status-page.env <<'E'
STATUS_PORT=8080
E
cat > /etc/systemd/system/status-page.service <<'U'
[Unit]
Description=Status page
After=network.target

[Service]
EnvironmentFile=/etc/status-page/status-page.env
ExecStart=/usr/bin/python3 -m http.server ${STATUS_PORT} --bind 127.0.0.1 --directory /srv/status
Restart=always
RestartSec=1

[Install]
WantedBy=multi-user.target
U

# The ledger API: a tiny HTTP service on 127.0.0.1:8080 with a health body.
cat > /opt/ledger/ledger_api.py <<'P'
#!/usr/bin/env python3
# Ledger API: answers every GET with a short health body on 127.0.0.1:8080.
import http.server

PORT = 8080

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = b"ledger-api ok\n"
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass  # keep the journal to start-up lines

server = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
print(f"ledger-api: OK listening on 127.0.0.1:{PORT}", flush=True)
server.serve_forever()
P
cat > /etc/systemd/system/ledger-api.service <<'U'
[Unit]
Description=Ledger API
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/ledger/ledger_api.py
# No Restart= here: the unit stays failed, so the start-up error is what you see.

[Install]
WantedBy=multi-user.target
U

systemctl daemon-reload
systemctl enable --now status-page
sleep 1
systemctl enable ledger-api
# The ledger's start fails on purpose; keep break.sh going so the lab is left in the fault state.
systemctl start ledger-api || true
sleep 1
