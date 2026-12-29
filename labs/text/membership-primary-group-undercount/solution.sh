#!/usr/bin/env bash
# SPOILER: join both membership sources and count distinct groups per rostered user.
set -euo pipefail
export LC_ALL=C
cd /srv/access-review
awk -F, '
  NR == FNR { users[$1] = 1; groups[$1 SUBSEP $2] = 1; next }
  $2 in users { groups[$2 SUBSEP $1] = 1 }
  END {
    for (key in groups) {
      split(key, parts, SUBSEP)
      totals[parts[1]]++
    }
    for (user in users) if (totals[user] >= 3) print user
  }
' roster.csv memberships.csv | sort > group-overlap.txt
