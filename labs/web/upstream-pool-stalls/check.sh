#!/usr/bin/env bash
# SPOILER: require unchanged application and deadlines, then exercise a burst after restarts.
set -uo pipefail
fail() { echo "$1"; exit 1; }
[[ $(sha256sum /opt/ledger-report/app.py 2>/dev/null | cut -d' ' -f1) == 589356a45e63336e1be2489ad3b4a805b2f563078bb9ad16197e5fcc3398256d ]] || fail 'application code changed or missing'
tmp=$(mktemp -d) || fail 'cannot create temporary directory'
trap 'rm -rf "$tmp"' EXIT
nginx -T >"$tmp/nginx.conf" 2>/dev/null || fail 'nginx configuration is invalid'
# Reject timeout overrides at any configuration level, including included files.
python3 - "$tmp/nginx.conf" <<'PY' || fail 'proxy deadlines changed'
import re
import sys

text = open(sys.argv[1]).read()
text = re.sub(r'#.*', '', text)
found = re.findall(r'\b(proxy_(?:connect|send|read)_timeout)\s+([^;\s]+)\s*;', text)
expected = [('proxy_connect_timeout', '1s'), ('proxy_send_timeout', '3s'), ('proxy_read_timeout', '3s')]
sys.exit(0 if sorted(found) == sorted(expected) else 1)
PY
systemctl restart ledger-report.service nginx.service >/dev/null 2>&1 || fail 'service restart failed'
# Type=simple reports startup before Gunicorn has bound its socket or loaded workers.
# A direct report proves readiness without exercising the faulty upstream pool yet.
python3 - <<'PY' || fail 'report service did not become ready after restart'
import time
import urllib.error
import urllib.request

opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
deadline = time.monotonic() + 2.5
while time.monotonic() < deadline:
    try:
        with opener.open('http://127.0.0.1:9187/report',
                         timeout=min(1, deadline - time.monotonic())) as response:
            if response.status == 200:
                break
    except (OSError, urllib.error.URLError):
        time.sleep(0.05)
else:
    raise SystemExit(1)
PY
# Each curl enforces its own four-second deadline; wait for all rather than serializing.
pids=()
for i in $(seq 1 24); do
  curl --noproxy '*' --silent --show-error --fail --max-time 4 \
    http://127.0.0.1:8187/report >"$tmp/$i" 2>/dev/null &
  pids+=("$!")
done
ok=1
for pid in "${pids[@]}"; do wait "$pid" || ok=0; done
[[ $ok == 1 ]] || fail 'a report request failed or exceeded four seconds'
for i in $(seq 1 24); do
  [[ $(cat "$tmp/$i") == '{"report":"ready","records":42}' ]] || fail 'a report response has unexpected content'
done
echo 'all report requests succeeded after service restarts'
