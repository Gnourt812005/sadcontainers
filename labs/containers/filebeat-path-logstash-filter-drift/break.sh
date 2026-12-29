#!/usr/bin/env bash
# SPOILER: introduce independent shipper-path and downstream service-filter drift.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

# Whole-directory mounts let config reloads see replacement files, too.
sed -i 's@/var/log/folio/jobs-\*.jsonl@/var/log/folio/run-*.ndjson@' filebeat.yml
sed -i 's/"folio-worker"/"folio-agent"/' pipeline.conf
podman inspect --format '{{.Image}}' "${LAB_PROJECT}_app_1" > .app-image-id
podman restart -t 0 "${LAB_PROJECT}_filebeat_1" >/dev/null
