#!/usr/bin/env bash
# SPOILER: exercise real concurrent writes and reports before and after a restart.
set -uo pipefail
fail() { echo "$1"; exit 1; }
db=/var/lib/reservations/bookings.db
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
prefix="check$(tr -d '-' < /proc/sys/kernel/random/uuid)"
[[ -f $db ]] || fail 'reservation database is missing'
systemctl is-active --quiet reservations.service || fail 'reservation service is not active'
sqlite3 "$db" "SELECT quote(id) || ':' || quote(token) FROM reservations ORDER BY id;" > "$work/before" || fail 'cannot read reservations'
grep -q "'initial-reservation'" "$work/before" || fail 'original reservation is missing'
report_before=$(sqlite3 "$db" 'SELECT runs FROM report_state WHERE id=1;') || fail 'cannot read report state'
[[ $report_before =~ ^[0-9]+$ ]] || fail 'report state is missing'
for round in 1 2 3 4; do
    if [[ $round == 3 ]]; then
        systemctl restart reservations.service || fail 'reservation service failed to restart'
        ready=0
        for ((attempt=0; attempt<20; attempt++)); do
            if curl -fsS --max-time 1 http://127.0.0.1:8539/report > /dev/null 2>&1; then ready=1; break; fi
            sleep 0.1
        done
        (( ready )) || fail 'report failed after restart'
    fi
    pids=()
    for i in {1..40}; do
        curl -fsS --max-time 8 -X POST --data-urlencode "token=${prefix}_${round}_${i}" http://127.0.0.1:8539/reserve > "$work/$round-$i" 2>/dev/null &
        pids+=("$!")
    done
    curl -fsS --max-time 8 http://127.0.0.1:8539/report > "$work/report-$round" 2>/dev/null &
    pids+=("$!")
    ok=1
    for pid in "${pids[@]}"; do wait "$pid" || ok=0; done
    (( ok )) || fail 'concurrent reservations or reporting failed'
    for i in {1..40}; do
        [[ $(cat "$work/$round-$i") == reserved ]] || fail 'unexpected reservation response'
    done
    [[ $(cat "$work/report-$round") =~ ^reservations:\ [0-9]+$ ]] || fail 'unexpected report response'
done
sqlite3 "$db" "SELECT quote(id) || ':' || quote(token) FROM reservations WHERE token NOT LIKE '${prefix}_%' ORDER BY id;" > "$work/after" || fail 'cannot read reservations'
cmp -s "$work/before" "$work/after" || fail 'existing reservations changed'
for round in 1 2 3 4; do
    for i in {1..40}; do
        count=$(sqlite3 "$db" "SELECT count(*) FROM reservations WHERE token='${prefix}_${round}_${i}';") || fail 'cannot read reservations'
        [[ $count == 1 ]] || fail 'a reservation is missing or duplicated'
    done
done
count=$(sqlite3 "$db" "SELECT count(*) FROM reservations WHERE token LIKE '${prefix}_%';") || fail 'cannot read reservations'
[[ $count == 160 ]] || fail 'unexpected reservation rows'
report_after=$(sqlite3 "$db" 'SELECT runs FROM report_state WHERE id=1;') || fail 'cannot read report state'
[[ $report_after =~ ^[0-9]+$ ]] && (( report_after >= report_before + 10 )) || fail 'reports did not update their state'
echo 'reservations and reports succeeded across restart'
