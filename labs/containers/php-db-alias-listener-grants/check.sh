#!/usr/bin/env bash
# SPOILER: end-to-end API round trip, unchanged source, real auth, survives recreation.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
api="${LAB_PROJECT}_api_1"
db="${LAB_PROJECT}_db_1"
url=http://127.0.0.1:9267
src_sha=fc927fcf3bfa103efc5aa02e9f03d871752cd5b14c39b18788686aeb2e172bbc

running() { [[ $(podman inspect -f '{{.State.Running}}' "$1" 2>/dev/null) == true ]]; }
running "$api" && running "$db" || fail 'Both the api and db containers must be running.'

# Application source must be the original.
sum=$(timeout 3s podman exec "$api" sha256sum /srv/app/index.php | cut -d' ' -f1) || fail 'Cannot read the application source.'
[[ $sum == "$src_sha" ]] || fail 'The application source was modified.'

# The app keeps its limited account and a service hostname (no IP literal or hosts-file shortcut).
[[ $(podman exec "$api" printenv DB_USER) == inventory_app ]] || fail 'The app must keep using the inventory_app account.'
host=$(podman exec "$api" printenv DB_HOST)
[[ $host != *[0-9].[0-9]*.[0-9]* && $host != localhost ]] || fail 'The database must be reached by service name.'
db_ips=$(podman inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$db")
resolved=$(timeout 3s podman exec "$api" getent hosts "$host" | cut -d' ' -f1) || fail 'The app cannot resolve its database host.'
grep -qwF -- "$resolved" <<<"$db_ips" || fail 'The database host does not resolve to the db container.'
! timeout 3s podman exec "$api" grep -qw -- "$host" /etc/hosts || fail 'Do not map the database host in /etc/hosts.'

# Authentication stays on and the app account stays narrow.
sql() { timeout 5s podman exec "$db" mariadb -N -B -e "$1"; }
[[ $(sql 'SELECT @@skip_grant_tables') == 0 ]] || fail 'Authentication must stay enabled.'
[[ $(sql "SELECT COUNT(*) FROM mysql.global_priv WHERE User=''") == 0 ]] || fail 'Anonymous accounts are not allowed.'
grants=$(sql "SHOW GRANTS FOR 'inventory_app'@'%'") || fail 'The inventory_app account is missing.'
! grep -Eiq 'ALL PRIVILEGES|WITH GRANT OPTION|ON `?\*`?\.`?\*`? TO' <<<"$(grep -v 'GRANT USAGE ON \*\.\*' <<<"$grants")" \
  || fail 'inventory_app has more privileges than it should.'
timeout 4s podman exec "$api" mariadb -h "$host" -u inventory_app -pwrong-password -e 'SELECT 1' >/dev/null 2>&1 \
  && fail 'The database accepts a wrong password.'

# Wait for the published API to serve seeded data.
items_ok() { curl --noproxy '*' -fsS --max-time 2 "$url/items" | grep '"BRK-204"' >/dev/null; }
for _ in $(seq 20); do items_ok 2>/dev/null && break; sleep 0.5; done
items_ok 2>/dev/null || fail 'GET /items does not return the seeded inventory.'
n=$(curl --noproxy '*' -fsS --max-time 2 "$url/items" | grep -o '"sku"' | wc -l)
[[ $n == 6 ]] || fail 'The seeded items are not all present.'
curl --noproxy '*' -fsS --max-time 2 "$url/adjustments/2" | grep 'supplier delivery' >/dev/null || fail 'Seeded adjustments are missing.'

# Create a fresh adjustment and read it back.
token="chk-$(date +%s%N)-$RANDOM"
resp=$(curl --noproxy '*' -sS --max-time 3 -X POST -H 'Content-Type: application/json' \
  -d "{\"sku\":\"WPR-451\",\"delta\":3,\"note\":\"$token\"}" "$url/adjustments") || fail 'POST /adjustments failed.'
id=$(grep -o '"id":[0-9]*' <<<"$resp" | cut -d: -f2) || true
[[ -n ${id:-} ]] || fail 'POST /adjustments did not create a record.'
curl --noproxy '*' -fsS --max-time 2 "$url/adjustments/$id" | grep "$token" >/dev/null || fail 'The new adjustment cannot be read back.'

# Recreate the stack (keeping volumes); the record and the fixes must persist.
podman-compose -p "$LAB_PROJECT" down -t 3 >/dev/null 2>&1 || fail 'Could not stop the stack.'
podman-compose -p "$LAB_PROJECT" up -d >/dev/null 2>&1 || fail 'Could not recreate the stack.'
for _ in $(seq 60); do
  curl --noproxy '*' -fsS --max-time 2 "$url/adjustments/$id" 2>/dev/null | grep "$token" >/dev/null && exit 0
  sleep 0.5
done
fail 'After recreation the adjustment is not retrievable.'
