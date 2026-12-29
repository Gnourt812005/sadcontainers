#!/usr/bin/env bash
# SPOILER: seeds a physical standby, then persists two independent replication faults.
set -euo pipefail
: "${LAB_PROJECT:?the runner supplies LAB_PROJECT}"
primary="${LAB_PROJECT}_primary_1"
standby="${LAB_PROJECT}_standby_1"

sql() {
  podman exec "$primary" psql -X -h /var/run/postgresql -U postgres -d postgres -v ON_ERROR_STOP=1 "$@"
}
ready=false
for ((i=0; i<40; i++)); do
  if podman exec "$primary" pg_isready -h /var/run/postgresql -U postgres >/dev/null 2>&1; then
    ready=true
    break
  fi
  sleep 0.1
done
"$ready" || { echo 'primary did not start'; exit 1; }
sql -c "CREATE ROLE stream_agent WITH LOGIN REPLICATION PASSWORD 'quarry-stream-47';"
sql -c 'CREATE DATABASE ledger;'
podman exec "$primary" psql -X -h /var/run/postgresql -U postgres -d ledger -v ON_ERROR_STOP=1 -c \
  "CREATE TABLE public.entries (id text PRIMARY KEY, note text NOT NULL); INSERT INTO public.entries VALUES ('opening-balance', 'ledger initialized');"

# Allow the initial backup; the broken rule is installed only after it completes.
podman exec -i "$primary" bash -s <<'INNER'
set -euo pipefail
cat > /var/lib/postgresql/data/pg_hba.conf <<'HBA'
local all all trust
host replication stream_agent all scram-sha-256
host all all all scram-sha-256
HBA
chown postgres:postgres /var/lib/postgresql/data/pg_hba.conf
INNER
sql -c 'SELECT pg_reload_conf();'
podman exec -u postgres "$standby" env PGPASSWORD=quarry-stream-47 \
  pg_basebackup -h primary -U stream_agent -D /var/lib/postgresql/data -R -X stream --checkpoint=fast

# postgres does not use PGHOST to override persisted primary_conninfo.
podman exec -i -u postgres "$standby" bash -s <<'INNER'
set -euo pipefail
cat > /var/lib/postgresql/data/postgresql.auto.conf <<'CONF'
primary_conninfo = 'host=127.0.0.1 port=5432 user=stream_agent password=quarry-stream-47 application_name=ledger_standby connect_timeout=2'
wal_retrieve_retry_interval = '500ms'
CONF
touch /var/lib/postgresql/data/.initialized
INNER
podman exec "$primary" sed -i 's/host replication stream_agent/host ledger stream_agent/' /var/lib/postgresql/data/pg_hba.conf
sql -c 'SELECT pg_reload_conf();'
