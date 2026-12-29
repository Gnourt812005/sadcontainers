#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# The expected rows are derived here from orders.csv itself, never stored.
set -u
src=/srv/exports/orders.csv
dir=/srv/exports/parts
limit=8192

[[ -f $src ]] || { echo "orders.csv is missing"; exit 1; }
# mapfile keeps a last line that has no trailing newline.
mapfile -t src_lines < "$src"
header=${src_lines[0]}
body=("${src_lines[@]:1}")

[[ -d $dir ]] || { echo "no parts directory at $dir"; exit 1; }
count=$(find "$dir" -mindepth 1 -maxdepth 1 | wc -l)
(( count == 7 )) || { echo "expected exactly 7 entries in $dir, found $count"; exit 1; }

got=()
for i in 1 2 3 4 5 6 7; do
  p="$dir/part-$i.csv"
  [[ -f $p && ! -L $p ]] || { echo "missing regular file part-$i.csv"; exit 1; }
  size=$(stat -c %s "$p")
  (( size <= limit )) || { echo "part-$i.csv is $size bytes, over the $limit-byte limit"; exit 1; }
  mapfile -t lines < "$p"
  (( ${#lines[@]} >= 2 )) || { echo "part-$i.csv has no data rows"; exit 1; }
  [[ ${lines[0]} == "$header" ]] || { echo "part-$i.csv does not start with the header line"; exit 1; }
  got+=("${lines[@]:1}")
done

(( ${#got[@]} == ${#body[@]} )) || { echo "parts hold ${#got[@]} data rows, expected ${#body[@]}"; exit 1; }
for (( k = 0; k < ${#body[@]}; k++ )); do
  [[ ${got[k]} == "${body[k]}" ]] || { echo "data row $((k + 1)) is lost, repeated, merged or out of order"; exit 1; }
done
