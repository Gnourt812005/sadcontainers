#!/usr/bin/env bash
# SPOILER: create revision and reservation exports for the audit.
set -euo pipefail

install -d -o learner -g learner -m 755 /srv/audit
install -d -m 700 /var/lib/warehouse-audit
# A run-specific suffix keeps the identifiers from being a reusable answer.
suffix=$(printf '%04x' "$RANDOM")
cat > /srv/audit/capacity.json <<EOF_DATA
[
  {"id":"amber-$suffix", "revision":2, "enabled":true, "slots":100},
  {"id":"birch-$suffix", "revision":1, "enabled":true, "slots":70},
  {"id":"cedar-$suffix", "revision":3, "enabled":true, "slots":45},
  {"id":"dune-$suffix", "revision":1, "enabled":true, "slots":90},
  {"id":"ember-$suffix", "revision":1, "enabled":true, "slots":50},
  {"id":"fir-$suffix", "revision":1, "enabled":false, "slots":100},
  {"id":"grove-$suffix", "revision":1, "enabled":true, "slots":44},
  {"id":"amber-$suffix", "revision":10, "enabled":true, "slots":55},
  {"id":"dune-$suffix", "revision":2, "enabled":false, "slots":90},
  {"id":"fir-$suffix", "revision":2, "enabled":true, "slots":46},
  {"id":"harbor-$suffix", "revision":1, "enabled":true, "slots":60},
  {"id":"harbor-$suffix", "revision":2, "enabled":true, "slots":30}
]
EOF_DATA
cat > /srv/audit/reservations.json <<EOF_DATA
[
  {"machine_id":"amber-$suffix", "slots":6},
  {"machine_id":"amber-$suffix", "slots":5},
  {"machine_id":"birch-$suffix", "slots":10},
  {"machine_id":"birch-$suffix", "slots":15},
  {"machine_id":"ember-$suffix", "slots":6},
  {"machine_id":"fir-$suffix", "slots":1},
  {"machine_id":"harbor-$suffix", "slots":5}
]
EOF_DATA
chmod 644 /srv/audit/capacity.json /srv/audit/reservations.json
sha256sum /srv/audit/capacity.json /srv/audit/reservations.json > /var/lib/warehouse-audit/input.sha256
