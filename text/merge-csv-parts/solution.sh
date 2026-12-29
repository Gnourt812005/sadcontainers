#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Name the parts in numeric order: a bare sales-*.csv glob sorts sales-10 before
# sales-2 and would also pick up the draft. awk FNR>1 drops each part's header
# and, unlike tail, prints a last line that has no newline as a full line.
set -euo pipefail
dir=/srv/ingest
out=/srv/reports/sales-all.csv
parts=("$dir"/sales-{1..14}.csv)
{
  head -n1 "${parts[0]}"
  awk 'FNR > 1' "${parts[@]}"
} > "$out"
chown learner:learner "$out"
