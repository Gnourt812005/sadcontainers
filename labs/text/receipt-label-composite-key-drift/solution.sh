#!/usr/bin/env bash
# SPOILER: join on warehouse and shipment reference, then deduplicate corrections.
set -euo pipefail
cd /srv/reconcile
awk -F '\t' 'BEGIN { OFS="\t" }
  FNR == 1 { next }
  NR == FNR { product[$1 SUBSEP $2] = $3; next }
  $4 != product[$2 SUBSEP $3] { print $1, product[$2 SUBSEP $3] }
' shipments.tsv receipts.tsv | LC_ALL=C sort -u > label-repairs.tsv
