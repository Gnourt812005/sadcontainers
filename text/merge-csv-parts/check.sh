#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# The expected rows are rebuilt from the part files on every run, never stored.
set -u
dir=/srv/ingest
out=/srv/reports/sales-all.csv

[[ -f $out ]] || { echo "no merged file at $out"; exit 1; }
[[ -f $dir/sales-1.csv ]] || { echo "the part files are missing from $dir"; exit 1; }
header=$(head -n1 "$dir/sales-1.csv")

# mapfile keeps a last line that has no trailing newline.
expected=()
for p in $(seq 1 14); do
  f=$dir/sales-$p.csv
  [[ -f $f ]] || { echo "part $p is missing from $dir"; exit 1; }
  mapfile -t lines < "$f"
  expected+=("${lines[@]:1}")
done

mapfile -t got < "$out"
(( ${#got[@]} >= 1 )) || { echo "the merged file is empty"; exit 1; }
[[ ${got[0]} == "$header" ]] || { echo "the first line is not the header"; exit 1; }

hdrs=0
for l in "${got[@]}"; do [[ $l == "$header" ]] && hdrs=$(( hdrs + 1 )); done
(( hdrs == 1 )) || { echo "the header line appears $hdrs times, expected once"; exit 1; }

body=("${got[@]:1}")
(( ${#body[@]} == ${#expected[@]} )) || {
  echo "the merged file has ${#body[@]} data rows, the parts hold ${#expected[@]}"; exit 1; }
for (( k = 0; k < ${#expected[@]}; k++ )); do
  [[ ${body[k]} == "${expected[k]}" ]] || {
    echo "data row $(( k + 1 )) differs from the parts (lost, glued to a neighbour, or out of order)"; exit 1; }
done
