#!/usr/bin/env bash
# SPOILER: leave Supervisor alive after a clean worker exit; the probe is stale too.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
worker="${LAB_PROJECT}_worker_1"

# The initial stack files contain both faults. Signal the running child rather
# than stopping it through supervisorctl, which would suppress restart by design.
for attempt in {1..12}; do
  pid=$(podman exec "$worker" supervisorctl -c /etc/supervisor/converter.conf pid converter 2>/dev/null || true)
  if [[ $pid =~ ^[0-9]+$ ]] && (( pid > 1 )); then
    podman exec "$worker" kill -TERM "$pid"
    for stopped in {1..12}; do
      status=$(podman exec "$worker" supervisorctl -c /etc/supervisor/converter.conf status converter || true)
      if [[ $status == *EXITED* ]]; then exit 0; fi
      sleep 0.1
    done
    echo 'worker did not settle after its exit' >&2
    exit 1
  fi
  sleep 0.1
done
echo 'conversion worker did not start' >&2
exit 1
