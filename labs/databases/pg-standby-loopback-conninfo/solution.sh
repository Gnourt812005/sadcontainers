#!/usr/bin/env bash
# SPOILER: correct physical-replication authentication and the persisted upstream address.
set -euo pipefail
: "${LAB_PROJECT:?the runner supplies LAB_PROJECT}"
primary="${LAB_PROJECT}_primary_1"
standby="${LAB_PROJECT}_standby_1"

podman exec "$primary" sed -i 's/host ledger stream_agent/host replication stream_agent/' /var/lib/postgresql/data/pg_hba.conf
podman exec "$primary" psql -X -h /var/run/postgresql -U postgres -d postgres -v ON_ERROR_STOP=1 -c 'SELECT pg_reload_conf();'
podman exec "$standby" sed -i 's/host=127.0.0.1/host=primary/' /var/lib/postgresql/data/postgresql.auto.conf
# A reload also interrupts the receiver's retry wait and applies primary_conninfo.
podman exec "$standby" runuser -u postgres -- pg_ctl reload -D /var/lib/postgresql/data
