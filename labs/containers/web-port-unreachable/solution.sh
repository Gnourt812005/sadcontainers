#!/usr/bin/env bash
# SPOILER: expose the app's listener through the existing local host port.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
sed -i 's/^WEB_BIND=.*/WEB_BIND=0.0.0.0/' web.env
sed -i 's/127.0.0.1:8941:8080/127.0.0.1:8941:8090/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
for attempt in {1..120}; do
  if curl --noproxy '*' --fail --silent --max-time 0.5 'http://127.0.0.1:8941/health' >/dev/null; then exit 0; fi
  sleep 0.25
done
echo 'The tracking service did not become reachable.' >&2
exit 1
