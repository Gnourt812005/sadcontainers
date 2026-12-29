#!/usr/bin/env bash
# SPOILER: append each missing execution once, keyed by day and ID.
set -euo pipefail
ledger=/srv/reconcile/executions.tsv
journal=/srv/reconcile/journal.tsv
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
awk -F '\t' 'BEGIN { OFS = FS }
  NR == FNR { if (FNR > 1) seen[$1 SUBSEP $2] = 1; next }
  FNR > 1 && $1 == "EXECUTION" && !seen[$2 SUBSEP $3]++ {
    print $2, $3, $4, $5, $6
  }
' "$ledger" "$journal" > "$tmp"
cat "$tmp" >> "$ledger"
