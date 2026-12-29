#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Test the end result: the app's password works over TCP, a wrong one is refused,
# and both still hold after a restart of the database.
set -uo pipefail
PW='orders-7Kq2-pw'

systemctl restart postgresql@17-main.service
for _ in $(seq 1 18); do
  runuser -u postgres -- psql -tAc 'select 1' >/dev/null 2>&1 && break
  sleep 0.5
done

out=$(PGPASSWORD="$PW" psql -h 127.0.0.1 -U appuser -d appdb -tAc 'select 42' 2>&1) \
  || { echo "the app's password login over 127.0.0.1 is refused: $out"; exit 1; }
[[ $out == 42 ]] || { echo "unexpected answer from the app login: $out"; exit 1; }

# A wrong password must still be refused, so a blanket "trust" rule does not pass.
if PGPASSWORD='not-the-password' psql -h 127.0.0.1 -U appuser -d appdb -tAc 'select 1' >/dev/null 2>&1; then
  echo "a wrong password was accepted over 127.0.0.1: authentication is not enforced"; exit 1
fi
exit 0
