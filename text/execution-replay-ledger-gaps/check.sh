#!/usr/bin/env bash
# SPOILER: compare the ledger with the journal and preserve the starting data.
set -euo pipefail
fail() { echo "$1"; exit 1; }
journal=/srv/reconcile/journal.tsv
ledger=/srv/reconcile/executions.tsv
baseline=/root/reconcile-baseline
[[ -f $journal && -f $ledger ]] || fail 'The journal or ledger is missing.'
cmp -s "$journal" "$baseline/journal.tsv" || fail 'The input journal has changed.'
# Check entire original rows, including multiplicity, independently of row order.
awk -F '\t' '
  NR == FNR { original[$0]++; next }
  { remaining[$0]++ }
  END { for (row in original) if (remaining[row] < original[row]) exit 1 }
' "$baseline/executions.tsv" "$ledger" || fail 'An original ledger row is missing or changed.'
# The journal is authoritative for keys; reject duplicates, extras and malformed rows.
awk -F '\t' '
  NR == FNR {
    if (FNR > 1 && $1 == "EXECUTION") expected[$2 SUBSEP $3] = 1
    next
  }
  FNR == 1 {
    if ($0 != "trading_day\texecution_id\tinstrument\tquantity\tprice") bad = 1
    next
  }
  {
    key = $1 SUBSEP $2
    if (NF != 5 || !($1 && $2 && $3 && $4 && $5) || !(key in expected) || seen[key]++) bad = 1
  }
  END {
    for (key in expected) if (!(key in seen)) bad = 1
    exit bad ? 1 : 0
  }
' "$journal" "$ledger" || fail 'The ledger does not contain each authoritative execution key exactly once.'
echo 'Execution ledger reconciled.'
