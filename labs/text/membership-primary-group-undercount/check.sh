#!/usr/bin/env bash
# SPOILER: recompute the distinct memberships and compare the exact output bytes.
set -euo pipefail
export LC_ALL=C
cd /srv/access-review
[[ -f group-overlap.txt ]] || { echo 'review output is missing'; exit 1; }
expected=$(mktemp)
trap 'rm -f "$expected"' EXIT
# Keep the roster as the authority for accounts; the pair key deduplicates both sources.
awk -F, '
  NR == FNR { roster[$1] = 1; pairs[$1 SUBSEP $2] = 1; next }
  ($2 in roster) { pairs[$2 SUBSEP $1] = 1 }
  END {
    for (pair in pairs) {
      split(pair, fields, SUBSEP)
      count[fields[1]]++
    }
    for (user in roster) if (count[user] >= 3) print user
  }
' roster.csv memberships.csv | sort > "$expected"
cmp -s "$expected" group-overlap.txt || { echo 'review output does not match the roster memberships'; exit 1; }
