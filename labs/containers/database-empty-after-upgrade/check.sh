#!/usr/bin/env bash
# SPOILER: compare original fields and test a new entry across a full restart.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
app="${LAB_PROJECT}_app_1"
podman volume exists "${LAB_PROJECT}_catalogue" || fail 'The volume holding the original catalogue is gone.'
original=$(podman run --rm --label io.github.platform-engineer.labs=1 -v "${LAB_PROJECT}_catalogue:/source" localhost/seed-inventory:1 python3 /opt/app.py dump /source) \
  || fail 'The original catalogue could not be read.'
fetch() {
  local attempt
  for attempt in {1..120}; do
    if curl --noproxy '*' --fail --silent --max-time 1 http://127.0.0.1:8943/items; then return 0; fi
    sleep 0.25
  done
  return 1
}
compare() {
  podman exec "$app" python3 -c '
import json, sys
original, current = map(json.loads, sys.argv[1:3])
# Records added later share the volume: the originals are the earliest of each seeded name.
seeded = {}
for item in sorted(original, key=lambda item: item["created"]):
    if item["name"] in ("Amber rye", "Blue lentil", "Winter millet"):
        seeded.setdefault(item["name"], item)
original = list(seeded.values())
assert len(original) == 3
assert all(item in current for item in original)
if len(sys.argv) > 3:
    assert json.loads(sys.argv[3]) in current
' "$@" >/dev/null 2>&1
}
current=$(fetch) || fail 'The inventory service is unavailable.'
compare "$original" "$current" || fail 'The original catalogue entries are missing or changed.'
token="check-$(date +%s%N)-$$-$RANDOM"
created=$(curl --noproxy '*' --fail --silent --max-time 2 -H 'Content-Type: application/json' -d "{\"name\":\"$token\"}" http://127.0.0.1:8943/items) \
  || fail 'The inventory service cannot add an entry.'
podman exec "$app" python3 -c 'import json,sys; x=json.loads(sys.argv[1]); assert x["name"] == sys.argv[2] and x["id"] and x["created"]' "$created" "$token" >/dev/null 2>&1 \
  || fail 'The new entry was not returned correctly.'
podman-compose -p "$LAB_PROJECT" down >/dev/null 2>&1 || fail 'The stack could not be stopped.'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'The stack could not be started.'
current=$(fetch) || fail 'The inventory service did not return after recreation.'
compare "$original" "$current" "$created" || fail 'The original or new entries did not survive recreation unchanged.'
echo 'Catalogue entries are intact and persistent.'
