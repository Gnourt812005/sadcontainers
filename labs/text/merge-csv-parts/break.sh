#!/usr/bin/env bash
# SPOILER: creates the export parts. Runs as root inside the lab via stdin.
# Randomised each boot. Every third part is saved without its final newline,
# which is what real exports sometimes do; plain `cat` then glues rows together.
# sales-draft.csv is a leftover that is NOT a part and must not be merged.
set -euo pipefail

dir=/srv/ingest
mkdir -p "$dir" /srv/reports
header='order_id,placed_at,region,amount,status'
regions=(north south east west)
statuses=(paid shipped refunded open)

for p in $(seq 1 14); do
  n=$(( 20 + RANDOM % 40 ))
  f=$dir/sales-$p.csv
  {
    echo "$header"
    for (( r = 1; r <= n; r++ )); do
      printf 'ORD-%05d,2026-12-%02dT%02d:%02d:00Z,%s,%d.%02d,%s\n' \
        $(( p * 1000 + r )) $(( 1 + RANDOM % 28 )) $(( RANDOM % 24 )) $(( RANDOM % 60 )) \
        "${regions[RANDOM % 4]}" $(( RANDOM % 500 + 1 )) $(( RANDOM % 100 )) "${statuses[RANDOM % 4]}"
    done
  } > "$f"
  if (( p % 3 == 0 )); then truncate -s -1 "$f"; fi
done

{
  echo "$header"
  for r in 1 2 3 4 5; do
    echo "ORD-09$r$r$r,2026-11-30T12:00:00Z,north,9.99,open"
  done
} > "$dir/sales-draft.csv"

chown -R learner:learner /srv/reports
