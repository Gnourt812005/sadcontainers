#!/usr/bin/env bash
# SPOILER: seed a tablespace, then break traversal, transaction policy, and grants.
set -euo pipefail

useradd --system --no-create-home --shell /usr/sbin/nologin sample_ingest
install -d -o root -g postgres -m 750 /srv/telemetry-store
install -d -o postgres -g postgres -m 700 /srv/telemetry-store/sample-data
systemctl start postgresql@17-main
runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE sample_ingest LOGIN;
CREATE ROLE sample_reader NOLOGIN;
CREATE ROLE sample_observer NOLOGIN;
CREATE DATABASE telemetry;
CREATE TABLESPACE sample_space LOCATION '/srv/telemetry-store/sample-data';
SQL
runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 -d telemetry <<'SQL'
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
CREATE TABLE public.samples (
    id bigserial PRIMARY KEY,
    source text NOT NULL,
    payload text NOT NULL,
    received_at timestamptz NOT NULL DEFAULT now()
) TABLESPACE sample_space;
INSERT INTO public.samples (id, source, payload) VALUES
    (1, 'fixture', 'north:18.25'),
    (2, 'fixture', 'east:21.50'),
    (3, 'fixture', 'west:19.75');
SELECT setval('public.samples_id_seq', 1000);
GRANT SELECT ON public.samples TO sample_ingest, sample_reader;
SQL

install -d /usr/local/libexec
cat > /usr/local/libexec/sample-ingest <<'SH'
#!/usr/bin/env bash
set -u
while :; do
    psql -X -v ON_ERROR_STOP=1 -d telemetry -c \
        "INSERT INTO public.samples (source, payload) VALUES ('collector', 'ambient:20.0') RETURNING id;"
    sleep 2
done
SH
chmod 755 /usr/local/libexec/sample-ingest
cat > /etc/systemd/system/sample-ingest.service <<'UNIT'
[Unit]
Description=Telemetry sample ingestion
After=postgresql@17-main.service
Wants=postgresql@17-main.service

[Service]
User=sample_ingest
ExecStart=/usr/local/libexec/sample-ingest
Restart=always
RestartSec=1

[Install]
WantedBy=multi-user.target
UNIT

# Debian's cluster configuration includes conf.d/*.conf in lexical order.
cat > /etc/postgresql/17/main/conf.d/60-ingestion-policy.conf <<'CONF'
default_transaction_read_only = on
CONF
pg_ctlcluster 17 main reload
# Only the ancestor loses traversal; the actual tablespace directory is correct.
chmod 740 /srv/telemetry-store
systemctl daemon-reload
systemctl enable --now sample-ingest.service
