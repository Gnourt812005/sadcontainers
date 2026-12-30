#!/usr/bin/env bash
# SPOILER: the published port and the app's loopback listener disagree.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
for attempt in {1..120}; do
  if [[ $(podman inspect --format '{{.State.Health.Status}}' "${LAB_PROJECT}_web_1" 2>/dev/null || true) == healthy ]]; then exit 0; fi
  sleep 0.25
done
echo 'The tracking service did not become healthy.' >&2
exit 1
