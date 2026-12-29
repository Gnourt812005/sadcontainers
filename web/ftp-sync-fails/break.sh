#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# The shop's data directory exists, but its feed directory is missing (a past cleanup removed it).
mkdir -p /var/lib/shop /usr/local/lib/shop /srv/ftp-mirror

# The mirror's copy of the price list (40 SKUs plus a header line).
# Twist: the mirror names it prices_latest.csv, but the sync script asks for prices-latest.csv.
{
  echo "sku,price_cents"
  for i in $(seq 1 40); do echo "SKU-$(printf '%04d' "$i"),$((RANDOM % 9000 + 100))"; done
} > /srv/ftp-mirror/prices_latest.csv

# The upstream mirror: anonymous, read-only FTP on a non-privileged port.
cat > /usr/local/lib/shop/ftp-mirror.py <<'PY'
#!/usr/bin/env python3
# FTP mirror for the price list. Anonymous and read-only.
from pyftpdlib.authorizers import DummyAuthorizer
from pyftpdlib.handlers import FTPHandler
from pyftpdlib.servers import FTPServer

auth = DummyAuthorizer()
auth.add_anonymous("/srv/ftp-mirror", perm="elr")  # e=cd, l=list, r=download; no writes
handler = FTPHandler
handler.authorizer = auth
FTPServer(("127.0.0.1", 2121), handler).serve_forever()
PY

# The shop API: it loads the price list at startup and refuses to start without it.
cat > /usr/local/lib/shop/api.py <<'PY'
#!/usr/bin/env python3
# Shop API: serves prices from the price list file.
import http.server
import sys

PRICES = "/var/lib/shop/feed/prices.csv"
try:
    with open(PRICES) as f:
        rows = f.read()
except OSError as e:
    sys.exit(f"shop-api: cannot load price list {PRICES}: {e.strerror}")

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body, ctype = {
            "/healthz": ("OK\n", "text/plain"),
            "/prices": (rows, "text/csv"),
        }.get(self.path, (None, None))
        if body is None:
            self.send_error(404)
            return
        data = body.encode()
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

http.server.ThreadingHTTPServer(("127.0.0.1", 8080), Handler).serve_forever()
PY
chmod 755 /usr/local/lib/shop/ftp-mirror.py /usr/local/lib/shop/api.py

# The sync job: copies the price list from the mirror into the feed directory.
# It assumes the feed directory exists, and does not create it.
cat > /usr/local/bin/pricelist-sync <<'SH'
#!/usr/bin/env bash
# Fetches the price list from the FTP mirror into the shop's feed directory.
set -euo pipefail
curl --fail --silent --show-error --max-time 20 \
  -o /var/lib/shop/feed/prices.csv \
  ftp://127.0.0.1:2121/prices-latest.csv
SH
chmod 755 /usr/local/bin/pricelist-sync

cat > /etc/systemd/system/ftp-mirror.service <<'U'
[Unit]
Description=Price list FTP mirror

[Service]
ExecStart=/usr/bin/python3 /usr/local/lib/shop/ftp-mirror.py

[Install]
WantedBy=multi-user.target
U

cat > /etc/systemd/system/pricelist-sync.service <<'U'
[Unit]
Description=Sync shop price list from the FTP mirror

[Service]
Type=oneshot
ExecStart=/usr/local/bin/pricelist-sync
U

cat > /etc/systemd/system/pricelist-sync.timer <<'U'
[Unit]
Description=Run the price list sync every 10 minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=10min
Unit=pricelist-sync.service

[Install]
WantedBy=timers.target
U

cat > /etc/systemd/system/shop-api.service <<'U'
[Unit]
Description=Shop API

[Service]
ExecStart=/usr/bin/python3 /usr/local/lib/shop/api.py

[Install]
WantedBy=multi-user.target
U

systemctl daemon-reload
systemctl enable --now ftp-mirror.service >/dev/null 2>&1

# Wait until the mirror answers, so the sync below has something to fetch from.
for _ in $(seq 1 20); do
  curl -fsS --max-time 2 -o /dev/null ftp://127.0.0.1:2121/ 2>/dev/null && break
  sleep 0.5
done

systemctl enable --now pricelist-sync.timer >/dev/null 2>&1
systemctl enable shop-api.service >/dev/null 2>&1
# These fail on purpose: the API has no price list and the first sync fails.
# Starting them here leaves the failed state visible (Result=exit-code) for the check.
systemctl start shop-api.service >/dev/null 2>&1 || true
systemctl start pricelist-sync.service >/dev/null 2>&1 || true
