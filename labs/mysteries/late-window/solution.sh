#!/usr/bin/env bash
# SPOILER: reads the website, then the records, the way a player would.
set -euo pipefail
export LC_ALL=C
c=/home/learner/cases/late-window
site=http://127.0.0.1:8787
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
list=$work/list
one() { [[ -n $1 && $1 != *$'\n'* ]]; }
# Sign the book, keep the badge, then follow the Link header page by page.
curl -fsS -c "$work/badge" -d 'name=Sen' "$site/visitors" >/dev/null
next=/payments
while [[ -n $next ]]; do
  curl -fsS -b "$work/badge" -D "$work/headers" "$site$next" >> "$list"
  next=$(tr -d '\r' < "$work/headers" | sed -n 's/^Link: <\(.*\)>; rel="next"$/\1/p')
done
investigate() {
  # Shed and letters: paid, but neither returned nor excused.
  slips='(green|blue|red|white) slip [0-9]+'
  bad=$(comm -23 <(grep ' paid$' "$list" | grep -oE "$slips" | sort) \
    <({ cat "$c/shed/returns.txt"; grep -l '^Decision: refund\.' "$c"/letters/*.txt | xargs cat; } | grep -oE "$slips" | sort -u)); one "$bad" || return 1
  row=$(grep " $bad  " "$list" | grep ' paid$'); one "$row" || return 1
  read -r refund at _ <<< "$row"
  # Server log: who paid it (POST, accepted), from which address?
  log=$c/server/access.log
  address=$(awk -v u="/payments/$refund/pay" '$6=="\"POST" && $7==u && $9==200 {print $1}' "$log"); one "$address" || return 1
  # Leases: the last laptop to get that address before then, and when.
  lease=$(awk -v a="$address" -v t="$at" '$2==a && $1<=t {l=$1 " " $5} END {print l}' "$c/server/leases.txt"); one "$lease" || return 1
  read -r since laptop <<< "$lease"
  until=$(awk -v a="$address" -v t="$at" '$2==a && $1>t {print $1; exit}' "$c/server/leases.txt")
  owner=$(sed -n 's/^Belongs to:  //p' "$c/laptops/$laptop.txt"); room=$(sed -n 's/^Lives in:    //p' "$c/laptops/$laptop.txt")
  # Doors: who was in that room at that minute?
  inside=$(awk -v t="$at" '$1<=t {s[$3 " " $4]=$2} END {for(n in s) if(s[n]=="in") print n}' "$c/doors/$room.txt" | sort)
  # Whose hours were looked up on that laptop while it had the address?
  numbers=$(awk -v a="$address" -v lo="$since" -v hi="${until:-24:00}" '
    {split($4,d,":"); t=d[2] ":" d[3]} $1==a && $7 ~ /^\/timesheets\// && t>=lo && t<hi {sub(/.*\//,"",$7); print $7}' "$log" | sort -u)
  names=$(while read -r id; do curl -fsS -b "$work/badge" "$site/timesheets/$id" | sed -n 's/^Name:  *//p'; done <<< "$numbers" | sort)
  name=$(comm -12 <(echo "$names") <(echo "$inside")); one "$name" || return 1
  printf 'culprit: %s\nrefund: %s\n' "$name" "$refund"
}
verdict=$(investigate)
printf '%s\n' "$verdict" > /home/learner/verdict.txt
chown learner:learner /home/learner/verdict.txt
