#!/usr/bin/env bash
# SPOILER: creates config drift, inaccessible state, and an unreconciled snapshot.
set -euo pipefail

useradd --system --no-create-home --shell /usr/sbin/nologin holdings
useradd --system --no-create-home --shell /usr/sbin/nologin holdings-old
install -d /usr/local/libexec /etc/holdings /etc/systemd/system/holdings.service.d
install -d -m 755 /srv/holdings-audit /srv/holdings-audit/journals
install -d -o holdings-old -g holdings-old -m 700 /var/lib/holdings

cat > /srv/holdings-audit/FORMAT.md <<'EOF'
# Holdings delivery journal v1

All journals in journals/*.tsv are UTF-8 with LF line endings and a header:
event_id, kind, instrument, quantity, reference (tab separated).
These are synthetic instruments and integer units, not monetary values.

TRADE rows have a signed integer quantity and reference '-'. REVERSAL rows
have quantity 0, instrument '-', and reference a TRADE event_id.
Delivery retries repeat the entire row with the same event_id, including across
files. An event takes effect once, regardless of delivery count. Distinct reversal
events may reference the same trade; that trade is still invalidated only once.
Reversal references apply across all journals, regardless of delivery order.
Every reference resolves to a trade; there are no reversal-of-reversal records.

The instrument universe is every instrument appearing in a TRADE, including
instruments whose trades are all reversed. Start each at zero; sum quantities
of distinct trades that have no reversal. Negative holdings are permitted.

balances.tsv has no header: instrument<TAB>integer balance<LF>, ordered by
instrument using C/ASCII ordering, with exactly one row per instrument, including
zero balances. The service loads this snapshot at startup, records its boot in
the configured state directory, and exposes the loaded bytes at /balances.
/health?challenge=TEXT returns a JSON receipt for the current process.
EOF

cat > /srv/holdings-audit/journals/morning.tsv <<'EOF'
event_id	kind	instrument	quantity	reference
e101	TRADE	ALDER	120	-
e102	TRADE	BIRCH	45	-
e103	TRADE	CEDAR	70	-
r201	REVERSAL	-	0	e104
e104	TRADE	ALDER	-35	-
e105	TRADE	DOGWOOD	19	-
e106	TRADE	ELM	-23	-
e101	TRADE	ALDER	120	-
r202	REVERSAL	-	0	e103
e107	TRADE	FIR	80	-
e108	TRADE	FIR	-80	-
e109	TRADE	BIRCH	-12	-
r203	REVERSAL	-	0	e105
e110	TRADE	GINKGO	11	-
r204	REVERSAL	-	0	e115
EOF
cat > /srv/holdings-audit/journals/evening.tsv <<'EOF'
event_id	kind	instrument	quantity	reference
e109	TRADE	BIRCH	-12	-
r202	REVERSAL	-	0	e103
e111	TRADE	ALDER	-17	-
e112	TRADE	CEDAR	9	-
e113	TRADE	ELM	8	-
r205	REVERSAL	-	0	e102
r206	REVERSAL	-	0	e105
e114	TRADE	HEMLOCK	-6	-
e115	TRADE	GINKGO	40	-
e116	TRADE	BIRCH	5	-
r203	REVERSAL	-	0	e105
e113	TRADE	ELM	8	-
r207	REVERSAL	-	0	e114
e117	TRADE	IRIS	26	-
e118	TRADE	IRIS	-26	-
e104	TRADE	ALDER	-35	-
EOF

cat > /srv/holdings-audit/balances.tsv <<'EOF'
ALDER	85
BIRCH	33
CEDAR	70
DOGWOOD	19
ELM	-23
FIR	80
EOF
chmod 644 /srv/holdings-audit/balances.tsv /srv/holdings-audit/journals/*.tsv

cat > /etc/holdings/server.json <<'EOF'
{
  "listen": "127.0.0.1",
  "port": 8873,
  "snapshot": "/srv/holdings-audit/balances.tsv",
  "state_dir": "/var/lib/holdings"
}
EOF

cat > /usr/local/libexec/holdings-server.py <<'PY'
import argparse
import json
import os
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

parser = argparse.ArgumentParser()
parser.add_argument('--config', required=True)
args = parser.parse_args()
config = json.loads(Path(args.config).read_text())
snapshot = Path(config['snapshot']).read_bytes()
# Keep a durable receipt so operations can identify the last successful boot.
Path(config['state_dir'], 'last-boot.json').write_text(
    json.dumps({'pid': os.getpid(), 'uid': os.getuid()}) + '\n')


class QueryHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == '/balances':
            body = snapshot
            content_type = 'text/tab-separated-values'
        elif url.path == '/health':
            body = json.dumps({
                'pid': os.getpid(), 'uid': os.getuid(),
                'challenge': parse_qs(url.query).get('challenge', [''])[0],
            }).encode()
            content_type = 'application/json'
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header('Content-Type', content_type)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


HTTPServer((config['listen'], config['port']), QueryHandler).serve_forever()
PY

cat > /etc/systemd/system/holdings.service <<'EOF'
[Unit]
Description=Holdings snapshot query service
After=network.target

[Service]
Type=simple
User=holdings
Group=holdings
ExecStart=/usr/bin/python3 /usr/local/libexec/holdings-server.py --config /etc/holdings/server.json
TimeoutStartSec=3
TimeoutStopSec=2

[Install]
WantedBy=multi-user.target
EOF
cat > /etc/systemd/system/holdings.service.d/deployment.conf <<'EOF'
[Service]
ExecStart=
ExecStart=/usr/bin/python3 /usr/local/libexec/holdings-server.py --config /etc/holdings/release-06.json
EOF

systemctl daemon-reload
systemctl enable holdings.service >/dev/null 2>&1
# Startup failure is the incident being installed, not a setup failure.
systemctl start holdings.service || true
