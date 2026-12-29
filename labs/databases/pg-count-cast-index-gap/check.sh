#!/usr/bin/env bash
# SPOILER: checks persistent data, useful index plans, and real timed API responses.
set -euo pipefail
fail() { echo "$1"; exit 1; }
systemctl restart shipment-api.service || fail 'shipment API could not restart'
systemctl is-active --quiet postgresql || fail 'PostgreSQL is not running'
actual=$(runuser -u postgres -- psql -X -A -t -v ON_ERROR_STOP=1 -d shipments -c "COPY (SELECT id, tenant_id, state, reference FROM shipments ORDER BY id) TO STDOUT" | sha256sum | cut -d' ' -f1) || fail 'could not read shipments'
[[ $actual == "$(cat /var/lib/shipment-audit/sha256)" ]] || fail 'shipment records have changed'
# Accept either a corrected numeric predicate or an expression index for the cast.
runuser -u postgres -- /usr/bin/python3 - 2>/dev/null <<'PY' || fail 'no usable tenant-and-state index plan'
import psycopg2
with psycopg2.connect(dbname='shipments') as conn:
    with conn.cursor() as cur:
        found = False
        for predicate in ("tenant_id = 101", "tenant_id::text = '101'"):
            cur.execute("EXPLAIN (FORMAT JSON) SELECT count(*) FROM shipments WHERE " + predicate + " AND state = 'ready'")
            plan = cur.fetchone()[0][0]['Plan']
            def usable(node):
                cond = node.get('Index Cond', '')
                return ('tenant_id' in cond and 'state' in cond) or any(usable(n) for n in node.get('Plans', []))
            found |= usable(plan)
        if not found:
            raise SystemExit(1)
PY
/usr/bin/python3 - 2>/dev/null <<'PY' || fail 'API counts are incorrect or a lookup exceeded 700 ms'
import json
import time
import urllib.request

# Allow the freshly restarted service to bind before timing the lookups.
for attempt in range(20):
    try:
        with urllib.request.urlopen('http://127.0.0.1:8471/count?tenant=101&state=ready', timeout=1):
            break
    except OSError:
        time.sleep(0.1)
else:
    raise SystemExit(1)

# Independent fixture formula, including both states and several tenant IDs.
for tenant in (101, 102, 173, 399, 777, 1300):
    for state in ('ready', 'sent'):
        expected = sum(1 for n in range(tenant - 101 or 1200, 600001, 1200)
                       if (('ready' if (n // 1200) % 3 == 0 else 'sent') == state))
        start = time.monotonic()
        with urllib.request.urlopen(f'http://127.0.0.1:8471/count?tenant={tenant}&state={state}', timeout=0.7) as response:
            result = json.load(response)
        if time.monotonic() - start > 0.7 or result != {'tenant': tenant, 'state': state, 'count': expected}:
            raise SystemExit(1)
PY
