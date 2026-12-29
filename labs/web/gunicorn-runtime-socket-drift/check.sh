#!/usr/bin/env bash
# SPOILER: require the original application and its response through both restarted services.
set -euo pipefail
fail() { echo "$1"; exit 1; }

[[ $(sha256sum /srv/shipment/app.py 2>/dev/null | cut -d ' ' -f1) == fe084ec4293ada9b7ee43979ec775244cc57a0ea00a8970bb344f955eb27c737 ]] || fail 'application source has changed or is missing'
systemctl restart shipment-api.service nginx.service >/dev/null 2>&1 || fail 'a service failed to restart'
systemctl is-active --quiet shipment-api.service && systemctl is-active --quiet nginx.service || fail 'a service is not active'
expected='{"shipments":[{"id":"SHP-104","status":"ready"},{"id":"SHP-219","status":"in-transit"}]}'
for _ in {1..12}; do
    direct=$(curl --noproxy '*' --max-time 0.2 -fsS --unix-socket /run/shipment/api.sock http://localhost/shipments 2>/dev/null || true)
    response=$(curl --noproxy '*' --max-time 0.2 -fsS http://127.0.0.1:8527/shipments 2>/dev/null || true)
    if [[ $direct == "$expected" && $response == "$expected" ]]; then
        exit 0
    fi
    sleep 0.25
done
fail 'shipment API response is unavailable or incorrect'
