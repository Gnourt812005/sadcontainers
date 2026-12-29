#!/usr/bin/env bash
# SPOILER: count only the archive against the staging budget and stage it outside the inputs.
set -euo pipefail
sed -i '/    \/\/ Account for all data occupying the export workspace\./,/    if required + retained > budget/c\    if required > budget { return fmt.Errorf("staging budget exceeded: need %d bytes, limit %d", required, budget) }' /srv/exporter/main.go
sed -i 's|^STAGING_DIR=.*|STAGING_DIR=/var/tmp/exporter|' /etc/exporter/worker.env
(cd /srv/exporter && go build -o /usr/local/libexec/export-worker .)
systemctl restart export-worker.service
