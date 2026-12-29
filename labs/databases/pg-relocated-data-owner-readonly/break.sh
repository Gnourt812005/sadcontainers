#!/usr/bin/env bash
# SPOILER: relocate the cluster with incorrect ownership and a read-only default.
set -euo pipefail

# Package installation normally creates this cluster; accommodate images where it did not.
if ! pg_lsclusters --no-header | awk '$1 == "17" && $2 == "main" {found=1} END {exit !found}'; then
  pg_createcluster 17 main
fi
id ingest >/dev/null 2>&1 || useradd --create-home --shell /bin/bash ingest
id deploy >/dev/null 2>&1 || useradd --create-home --shell /bin/bash deploy
systemctl start postgresql@17-main.service
sudo -u postgres psql -v ON_ERROR_STOP=1 --dbname=postgres <<'SQL'
CREATE ROLE ingest LOGIN;
CREATE DATABASE measurements OWNER ingest;
SQL
sudo -u postgres psql -v ON_ERROR_STOP=1 --dbname=measurements <<'SQL'
CREATE TABLE public.readings (measurement_id text PRIMARY KEY, value integer NOT NULL);
INSERT INTO public.readings VALUES ('sensor-north', 41), ('sensor-south', 73), ('sensor-west', 19);
ALTER TABLE public.readings OWNER TO ingest;
SQL
systemctl stop postgresql@17-main.service
install -d -m 755 /srv/measurements
cp -a /var/lib/postgresql/17/main /srv/measurements/data
chown -R deploy:deploy /srv/measurements/data
sed -i "s|^[[:space:]]*data_directory[[:space:]]*=.*|data_directory = '/srv/measurements/data'|" /etc/postgresql/17/main/postgresql.conf
# Debian's main configuration includes conf.d/*.conf in lexical order.
cat > /etc/postgresql/17/main/conf.d/maintenance.conf <<'CONF'
default_transaction_read_only = on
CONF
# Leave the failed service visible in systemd and its journal.
systemctl start postgresql@17-main.service || true
