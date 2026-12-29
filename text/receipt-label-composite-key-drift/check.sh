#!/usr/bin/env bash
# SPOILER: recompute corrections from intact inputs and compare exact output.
set -euo pipefail
cd /srv/reconcile || { echo 'reconciliation directory is missing'; exit 1; }
sha256sum -c --status /root/receipt-label-audit/inputs.sha256 || { echo 'input files changed'; exit 1; }
[[ -f label-repairs.tsv ]] || { echo 'repair file is missing'; exit 1; }
expected=$(mktemp)
trap 'rm -f "$expected"' EXIT
# Each shipment is identified by both warehouse and reference; receipt rows can repeat.
awk -F '\t' 'BEGIN { OFS="\t" }
  FNR == 1 { next }
  NR == FNR { product[$1 SUBSEP $2] = $3; next }
  { key = $2 SUBSEP $3; if ($4 != product[key]) print $1, product[key] }
' shipments.tsv receipts.tsv | LC_ALL=C sort -u > "$expected"
cmp -s "$expected" label-repairs.tsv || { echo 'repair file does not match the required corrections'; exit 1; }
echo 'receipt corrections match'
