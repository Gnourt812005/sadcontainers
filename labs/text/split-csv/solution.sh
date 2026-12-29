#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Cut by byte position, not by line count: each part gets one seventh of the
# bytes, so a dense block of long rows cannot overload a single part.
# Every part starts with the header; parts are numbered 1..7.
set -euo pipefail
src=/srv/exports/orders.csv
out=/srv/exports/parts
mkdir -p "$out"
rm -f "$out"/part-*.csv
header=$(head -n1 "$src")
total=$(tail -n +2 "$src" | wc -c)
tail -n +2 "$src" | awk -v total="$total" -v header="$header" -v out="$out" '
  {
    part = int(bytes * 7 / total) + 1   # which seventh of the data this row starts in
    if (part > 7) part = 7
    f = out "/part-" part ".csv"
    if (!(part in seen)) { print header > f; seen[part] = 1 }
    print > f
    bytes += length($0) + 1
  }'
chown -R learner:learner /srv/exports
