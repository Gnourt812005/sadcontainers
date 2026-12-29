#!/usr/bin/env bash
# SPOILER: require live inventory through the unchanged dashboard after restart.
set -euo pipefail
fail() { echo "$1"; exit 1; }

# Compare the complete file set as well as the contents.
baseline=/var/lib/inventory-lab/files.sha256
current=$(mktemp)
original=$(mktemp)
cp /srv/inventory-service/inventory.json "$original"
cleanup() { cp "$original" /srv/inventory-service/inventory.json; rm -f "$original" "$current"; }
trap cleanup EXIT
(cd / && find etc/apache2 srv/inventory-dashboard -type f -print0 | sort -z | xargs -0 sha256sum; find etc/apache2 srv/inventory-dashboard -type l -printf '%p -> %l\n' | sort) > "$current"
cmp -s "$baseline" "$current" || fail 'Apache configuration or dashboard source has changed'
systemctl restart inventory.service apache2.service || fail 'A required service failed to restart'
systemctl is-active --quiet outbound-proxy.service || fail 'The outbound proxy is not running'

probe() {
    local items=$1 units=$2 body
    for _ in {1..18}; do
        body=$(curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8896/ 2>/dev/null || true)
        if [[ $body == *"<p>Items: $items</p>"* && $body == *"<p>Units: $units</p>"* ]]; then return 0; fi
        sleep 0.25
    done
    return 1
}
probe 17 284 || fail 'Dashboard does not show the seeded inventory'
# A second value prevents a static response from satisfying the check.
printf '{"items": 23, "units": 391}\n' > /srv/inventory-service/inventory.json
probe 23 391 || fail 'Dashboard does not reflect live inventory changes'
echo 'Dashboard serves live inventory after restart'
