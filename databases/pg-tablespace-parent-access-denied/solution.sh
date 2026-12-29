#!/usr/bin/env bash
# SPOILER: restore traversal, remove the read-only policy, and grant narrow rights.
set -euo pipefail

chmod 750 /srv/telemetry-store
sed -i 's/^[[:space:]]*default_transaction_read_only[[:space:]]*=.*/default_transaction_read_only = off/' \
    /etc/postgresql/17/main/conf.d/60-ingestion-policy.conf
pg_ctlcluster 17 main reload
runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 -d telemetry <<'SQL'
GRANT INSERT ON public.samples TO sample_ingest;
GRANT USAGE ON SEQUENCE public.samples_id_seq TO sample_ingest;
SQL
