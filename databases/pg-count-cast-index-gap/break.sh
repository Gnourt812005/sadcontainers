#!/usr/bin/env bash
# SPOILER: creates the unindexed table and the API's cast predicate.
set -euo pipefail

systemctl start postgresql
runuser -u postgres -- psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE shipment LOGIN;
CREATE DATABASE shipments OWNER shipment;
SQL
runuser -u postgres -- psql -v ON_ERROR_STOP=1 -d shipments <<'SQL'
CREATE TABLE shipments (
  id integer PRIMARY KEY,
  tenant_id integer NOT NULL,
  state text NOT NULL,
  reference text NOT NULL
);
INSERT INTO shipments
SELECT n, 101 + (n % 1200),
       CASE WHEN (n / 1200) % 3 = 0 THEN 'ready' ELSE 'sent' END,
       'parcel-' || n
FROM generate_series(1, 600000) AS n;
ALTER TABLE shipments OWNER TO shipment;
ANALYZE shipments;
SQL
# Peer authentication maps the service's Unix account to its database role.
useradd --system --home-dir /nonexistent --shell /usr/sbin/nologin shipment
install -d -m 755 /opt/shipment-api /var/lib/shipment-audit
cat > /opt/shipment-api/server.py <<'PY'
#!/usr/bin/python3
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse
import psycopg2

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        params = parse_qs(urlparse(self.path).query)
        try:
            if urlparse(self.path).path != '/count':
                raise ValueError('unknown path')
            tenant = int(params['tenant'][0])
            state = params['state'][0]
            if tenant < 0 or state not in ('ready', 'sent'):
                raise ValueError('invalid parameters')
            with psycopg2.connect(dbname='shipments', user='shipment') as conn:
                with conn.cursor() as cur:
                    cur.execute('SELECT count(*) FROM shipments WHERE tenant_id::text = %s AND state = %s', (str(tenant), state))
                    count = cur.fetchone()[0]
            body = json.dumps({'tenant': tenant, 'state': state, 'count': count}).encode()
            self.send_response(200)
        except (KeyError, ValueError):
            body = b'{"error":"invalid request"}'
            self.send_response(400)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

ThreadingHTTPServer(('127.0.0.1', 8471), Handler).serve_forever()
PY
cat > /etc/systemd/system/shipment-api.service <<'UNIT'
[Unit]
Description=Shipment dashboard API
After=postgresql.service
Requires=postgresql.service

[Service]
User=shipment
ExecStart=/usr/bin/python3 /opt/shipment-api/server.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
# Capture every original row in a stable order to detect data changes.
runuser -u postgres -- psql -X -A -t -d shipments -c "COPY (SELECT id, tenant_id, state, reference FROM shipments ORDER BY id) TO STDOUT" | sha256sum | cut -d' ' -f1 > /var/lib/shipment-audit/sha256
chmod 600 /var/lib/shipment-audit/sha256
systemctl daemon-reload
systemctl enable --now shipment-api.service
