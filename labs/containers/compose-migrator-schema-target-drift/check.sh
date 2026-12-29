#!/usr/bin/env bash
# SPOILER: recreate the stack, then require: migrator exited 0 on the booking DB with the
# recorded checksums, seeds intact, and a fresh booking round-trips over verified HTTPS.
set -uo pipefail
fail() { echo "$*"; exit 1; }
P="$LAB_PROJECT"
psqlb() { podman exec -e PGPASSWORD=booking "${P}_db_1" psql -U booking -d "${3:-booking}" -Atc "$1"; }

podman-compose -p "$P" down >/dev/null 2>&1
podman-compose -p "$P" up -d >/dev/null 2>&1 || fail 'the stack did not come up'

# Migrator must finish with exit code 0.
for _ in $(seq 1 60); do
  st=$(podman inspect -f '{{.State.Status}} {{.State.ExitCode}}' "${P}_migrator_1" 2>/dev/null || true)
  [[ $st == 'exited 0' ]] && break
  [[ $st == exited* ]] && fail 'the migrator finished with an error'
  sleep 0.5
done
[[ ${st:-} == 'exited 0' ]] || fail 'the migrator did not complete'

# Ledger and schema in the application database, with the supplied migration files' checksums.
for v in 1 2; do
  f=$(podman run --rm --entrypoint sh "localhost/${P}_migrator:latest" -c "sha256sum /migrations/00${v}_*.sql | cut -d' ' -f1") || fail 'cannot read migration files'
  [[ $(psqlb "select checksum from public.schema_migrations where version=$v" 2>/dev/null) == "$f" ]] || fail "migration $v is not recorded correctly in the application database"
done
[[ $(psqlb "select count(*) from information_schema.columns where table_schema='booking' and table_name='bookings' and column_name='party_size'") == 1 ]] || fail 'the bookings table lacks the current schema'
[[ $(psqlb "select count(*) from booking.bookings where guest in ('Ines Marlow','Tomasz Reyes','Hana Okafor')") == 3 ]] || fail 'seeded bookings are missing'

# End-to-end over HTTPS, verified against the supplied root only.
guest="guest-$RANDOM$RANDOM"
body=
for _ in $(seq 1 30); do
  body=$(curl -fsS --max-time 3 --cacert certs/root.pem -H 'Content-Type: application/json' \
    -d "{\"guest\":\"$guest\",\"slot\":\"2026-04-01T20:00\",\"party_size\":4}" https://127.0.0.1:9571/bookings 2>/dev/null) && break
  sleep 0.5
done
[[ -n $body ]] || fail 'HTTPS request to /bookings failed'
id=$(sed -n 's/.*"id":\([0-9]*\).*/\1/p' <<<"$body")
[[ -n $id ]] || fail 'no booking id returned'
got=$(curl -fsS --max-time 3 --cacert certs/root.pem "https://127.0.0.1:9571/bookings/$id" 2>/dev/null) || fail 'cannot read the booking back'
[[ $got == *"\"guest\":\"$guest\""* && $got == *'"party_size":4'* ]] || fail 'the booking read back differs'
[[ $(psqlb "select count(*) from booking.bookings where guest='$guest'") == 1 ]] || fail 'the booking is not stored in the application database'
echo 'bookings round-trip over verified HTTPS'
