#!/usr/bin/env bash
# SPOILER: leave a stale workshop next hop and no archive return route.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
printf '%s\n' '10.213.87.0/24 via 10.213.41.99' > net/workshop.routes
: > net/archive.routes
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
for attempt in {1..40}; do
  if podman exec "${LAB_PROJECT}_workshop_1" curl -fsS --max-time 1 http://127.0.0.1:8080/ >/dev/null 2>&1 &&
     podman exec "${LAB_PROJECT}_archive_1" curl -fsS --max-time 1 http://127.0.0.1:8080/ >/dev/null 2>&1; then
    exit 0
  fi
  sleep 0.25
done
echo 'Services did not start.' >&2
exit 1
