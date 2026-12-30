#!/usr/bin/env bash
# SPOILER: the wrapper leaves the renderer as a child and the deadline is too short.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
mkdir -p data
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
for attempt in {1..80}; do
  if curl --noproxy '*' -fsS --max-time 0.3 http://127.0.0.1:8945/ >/dev/null 2>&1; then exit 0; fi
  sleep 0.1
done
echo 'Renderer did not start.' >&2
exit 1
