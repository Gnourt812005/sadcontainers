#!/usr/bin/env bash
# SPOILER: verify source-preserving requests and network membership before and after recreation.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
workshop="${LAB_PROJECT}_workshop_1"
archive="${LAB_PROJECT}_archive_1"
gateway="${LAB_PROJECT}_gateway_1"

verify() {
# Inspect live membership so an extra attachment cannot bypass the gateway.
for entry in "$workshop:10.213.41.10" "$archive:10.213.87.10" "$gateway:10.213.41.2,10.213.87.2"; do
  container=${entry%%:*}; expected=${entry#*:}
  actual=$(podman inspect --format '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$container") || fail 'A service is unavailable.'
  actual=$(tr ' ' '\n' <<< "$actual" | sed '/^$/d' | sort | paste -sd, -)
  [[ $actual == "$expected" ]] || fail 'The network membership or host addresses have changed.'
done

for attempt in {1..20}; do
  from_workshop=$(podman exec "$workshop" curl --noproxy '*' -fsS --max-time 0.3 http://10.213.87.10:8080/ 2>/dev/null || true)
  from_archive=$(podman exec "$archive" curl --noproxy '*' -fsS --max-time 0.3 http://10.213.41.10:8080/ 2>/dev/null || true)
  if [[ $from_workshop =~ ^[0-9a-f]{32}\ 10\.213\.41\.10$ && $from_archive =~ ^[0-9a-f]{32}\ 10\.213\.87\.10$ ]]; then
    return 0
  fi
  sleep 0.25
done
return 1
}
verify || fail 'Both services must retain their network membership and respond with original source addresses.'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'The stack could not be recreated.'
verify || fail 'Both services must communicate with original source addresses after recreation.'
echo 'Both services communicate with original source addresses after recreation.'
