#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
# Layout: status-page serves the real status on 8080; cache-proxy (3128) answers
# every request with an old cached copy; the job's environment routes its fetch
# through that proxy, and its URL points at the wrong port (8081).
set -euo pipefail

mkdir -p /srv/status-page /usr/local/libexec

# The real, current status page.
printf 'service: ledger-sync\nstate: ok\nlast-run: 2026-12-21T06:00:00Z\n' > /srv/status-page/status.txt

# Stale cache of an old status, served by the proxy for any URL.
cat > /usr/local/libexec/cache-proxy <<'S'
#!/usr/bin/env python3
# Caching forward proxy for the office network. Replies from its cache.
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

CACHED = b"service: ledger-sync\nstate: degraded\nlast-run: 2026-11-30T06:00:00Z\n"

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(CACHED)))
        self.end_headers()
        self.wfile.write(CACHED)

ThreadingHTTPServer(("127.0.0.1", 3128), Handler).serve_forever()
S
chmod 755 /usr/local/libexec/cache-proxy

# The job: fetch the status page and replace the copy in one step.
cat > /usr/local/libexec/status-snapshot <<'S'
#!/usr/bin/env bash
# Copies the status page into the state directory, so readers never see a half-written file.
set -euo pipefail
URL=http://127.0.0.1:8081/status.txt
OUT=/var/lib/status-snapshot/status.txt
tmp=$(mktemp)
curl -fsS "$URL" -o "$tmp"
mv "$tmp" "$OUT"
S
chmod 755 /usr/local/libexec/status-snapshot

cat > /etc/systemd/system/status-page.service <<'S'
[Unit]
Description=Status page
After=network.target

[Service]
ExecStart=/usr/bin/python3 -m http.server 8080 --bind 127.0.0.1 --directory /srv/status-page
Restart=on-failure

[Install]
WantedBy=multi-user.target
S

cat > /etc/systemd/system/cache-proxy.service <<'S'
[Unit]
Description=Office caching proxy
After=network.target

[Service]
ExecStart=/usr/local/libexec/cache-proxy
Restart=on-failure

[Install]
WantedBy=multi-user.target
S

cat > /etc/systemd/system/status-snapshot.service <<'S'
[Unit]
Description=Copy the status page to the local snapshot
After=network.target cache-proxy.service

[Service]
Type=oneshot
StateDirectory=status-snapshot
ExecStart=/usr/local/libexec/status-snapshot
S

# Environment for the job: outbound HTTP goes through the office proxy.
mkdir -p /etc/systemd/system/status-snapshot.service.d
cat > /etc/systemd/system/status-snapshot.service.d/proxy.conf <<'S'
[Service]
Environment=http_proxy=http://127.0.0.1:3128
Environment=https_proxy=http://127.0.0.1:3128
S

systemctl daemon-reload
systemctl enable --now status-page.service cache-proxy.service

# Wait until both servers answer, so the first run below is not racing their startup.
for _ in $(seq 1 40); do
  curl -fsS --noproxy '*' http://127.0.0.1:8080/status.txt >/dev/null 2>&1 \
    && curl -fsS --noproxy '*' -x http://127.0.0.1:3128 http://127.0.0.1:8080/status.txt >/dev/null 2>&1 && break
  sleep 0.1
done

# Run the job once, so the stale copy exists before the learner starts.
systemctl start status-snapshot.service
