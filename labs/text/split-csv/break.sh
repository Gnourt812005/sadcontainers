#!/usr/bin/env bash
# SPOILER: creates the export. Runs as root inside the lab via stdin.
# Randomised each boot. A 7-way split by bytes fits the limit, but a naive
# line-count split puts a dense block of long rows into one part, which goes over.
set -euo pipefail

dir=/srv/exports
f=$dir/orders.csv
mkdir -p "$dir"

words=(alpha bravo cedar delta ember fjord garnet harbor iris juniper kestrel lumen maple nimbus onyx pine quartz river slate tundra umber vale willow)
# Free-text memo: random words, no commas, so the CSV stays simple.
memo() {
  local n=$1 s=""
  while (( ${#s} < n )); do s+="${words[RANDOM % ${#words[@]}]} "; done
  printf '%s' "${s% }"
}

total=$(( 380 + RANDOM % 60 ))
heavy_len=$(( 60 + RANDOM % 20 ))
heavy_start=$(( total / 3 + RANDOM % (total / 6) ))
statuses=(open shipped paid refunded)

header='order_id,placed_at,customer,sku,qty,unit_price,status,memo'
rows=()
for (( i = 0; i < total; i++ )); do
  if (( i >= heavy_start && i < heavy_start + heavy_len )); then
    m=$(memo $(( 180 + RANDOM % 60 )))
  else
    m=$(memo $(( RANDOM % 16 )))
  fi
  rows+=("$(printf 'ORD-%d,2026-12-%02dT%02d:%02d:00Z,cust-%04d,SKU-%05d,%d,%d.%02d,%s,%s' \
    $(( 20001 + i )) $(( 1 + RANDOM % 28 )) $(( RANDOM % 24 )) $(( RANDOM % 60 )) \
    $(( RANDOM % 900 + 1 )) $(( RANDOM % 99999 )) $(( 1 + RANDOM % 9 )) \
    $(( RANDOM % 200 + 1 )) $(( RANDOM % 100 )) "${statuses[RANDOM % 4]}" "$m")")
done

# No newline after the last row: real exports often end that way.
{
  printf '%s' "$header"
  for r in "${rows[@]}"; do printf '\n%s' "$r"; done
} > "$f"
chown -R learner:learner "$dir"
