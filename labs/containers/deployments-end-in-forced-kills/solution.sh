#!/usr/bin/env bash
# SPOILER: replace the wrapper process and allow the current job time to finish.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
sed -i 's/^python3 /exec python3 /' entrypoint.sh
sed -i 's/stop_grace_period: 2s/stop_grace_period: 8s/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
for attempt in {1..80}; do
  if curl --noproxy '*' -fsS --max-time 0.3 http://127.0.0.1:8945/ >/dev/null 2>&1; then exit 0; fi
  sleep 0.1
done
echo 'Renderer did not start.' >&2
exit 1
