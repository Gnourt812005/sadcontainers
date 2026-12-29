#!/usr/bin/env bash
# SPOILER: verify real ingestion, the relocated cluster, seed data and restart durability.
set -euo pipefail
fail() { echo "$1"; exit 1; }
export PGCONNECT_TIMEOUT=2 PGOPTIONS='-c statement_timeout=3000'
query() { sudo -u ingest psql -X -qAt -v ON_ERROR_STOP=1 -h /var/run/postgresql -d measurements "$@" 2>/dev/null; }

systemctl is-active --quiet postgresql@17-main.service || fail 'the database service is not running'
# PostgreSQL restricts data_directory visibility to privileged database roles.
# Inspect server configuration as its administrator; exercise ingestion as ingest.
data_directory=$(sudo -u postgres psql -X -qAt -v ON_ERROR_STOP=1 -h /var/run/postgresql -d measurements -c 'SHOW data_directory' 2>/dev/null) || fail 'the database configuration cannot be read'
[[ $data_directory == /srv/measurements/data ]] || fail 'the relocated database is not serving'
seed="$(query -c "SELECT string_agg(measurement_id || ':' || value, ',' ORDER BY measurement_id) FROM public.readings WHERE measurement_id IN ('sensor-north','sensor-south','sensor-west')")" || fail 'the seeded measurements cannot be read'
[[ $seed == 'sensor-north:41,sensor-south:73,sensor-west:19' ]] || fail 'the seeded measurements changed'

id="check-$(cat /proc/sys/kernel/random/uuid)"
query -c "INSERT INTO public.readings (measurement_id, value) VALUES ('$id', 8675309)" >/dev/null || fail 'the ingestion account cannot insert a measurement'
[[ $(query -c "SELECT value FROM public.readings WHERE measurement_id = '$id'") == 8675309 ]] || fail 'the inserted measurement cannot be retrieved'
systemctl restart postgresql@17-main.service >/dev/null 2>&1 || fail 'the database service did not restart'
[[ $(query -c "SELECT value FROM public.readings WHERE measurement_id = '$id'") == 8675309 ]] || fail 'the inserted measurement did not survive restart'
seed="$(query -c "SELECT string_agg(measurement_id || ':' || value, ',' ORDER BY measurement_id) FROM public.readings WHERE measurement_id IN ('sensor-north','sensor-south','sensor-west')")" || fail 'the seeded measurements cannot be read after restart'
[[ $seed == 'sensor-north:41,sensor-south:73,sensor-west:19' ]] || fail 'the seeded measurements changed after restart'
query -c "DELETE FROM public.readings WHERE measurement_id = '$id'" >/dev/null || fail 'the checker measurement could not be removed'
echo 'ingestion and restart durability verified'
