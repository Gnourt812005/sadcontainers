#!/usr/bin/env bash
# SPOILER: verify the records and reconstruct the supported verdict.
set -euo pipefail
export LC_ALL=C
c=/home/learner/cases/late-window
p=/var/lib/quay-archive/evidence
manifest=/var/lib/sadcontainers/late-window/manifest
verdict=/home/learner/verdict.txt
if [[ ! -f $manifest ]] || ! sha256sum -c --status "$manifest" 2>/dev/null; then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
if [[ ! -f $verdict ]]; then echo 'Verdict file missing.'; exit 1; fi
if [[ -L $verdict ]] || [[ $(wc -c < "$verdict") -gt 1024 ]]; then
  echo 'Wrong format; expected keys: culprit, refund.'; exit 1
fi
# Normalize whitespace and CR without accepting duplicate or unknown keys.
parsed=$(awk '
  {gsub(/\r/,""); sub(/^[[:space:]]+/,""); sub(/[[:space:]]+$/,""); if($0=="") next
   pos=index($0,":"); if(!pos) {bad=1;next}
   k=substr($0,1,pos-1); v=substr($0,pos+1); sub(/[[:space:]]+$/, "",k); sub(/^[[:space:]]+/,"",v); sub(/[[:space:]]+$/, "",v)
   if((k!="culprit" && k!="refund") || seen[k]++ || v=="") bad=1
   val[k]=v; count++}
  END {if(bad || count!=2) exit 1; print val["culprit"]; print val["refund"]}' "$verdict") || { echo 'Wrong format; expected keys: culprit, refund.'; exit 1; }
one() { [[ -n $1 && $1 != *$'\n'* ]]; }
# The same records the website shows, read directly: a stopped website is not
# the player's answer, and the check must not depend on it.
list=$(mktemp)
trap 'rm -f "$list"' EXIT
awk -F '\t' '{printf "%-9s %s  %-15s  %6s  %s\n",$1,$2,$3,$4,$5}' "$p/refunds.tsv" > "$list"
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
  names=$(while read -r id; do awk -F '\t' -v id="$id" '$1==id {print $2}' "$p/staff.tsv"; done <<< "$numbers" | sort)
  name=$(comm -12 <(echo "$names") <(echo "$inside")); one "$name" || return 1
  printf '%s\n' "$name" "$refund" "$owner"
}
if ! result=$(investigate); then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
mapfile -t answer <<< "$result"
mapfile -t given <<< "$parsed"

# Two wrong accusations close the case, so guessing through a short list does
# not work. Only a new, complete verdict counts: checking the same one again,
# or one with a missing line, costs nothing.
tries=/var/lib/sadcontainers/late-window/tries
touch "$tries"
closed='Two wrong accusations: Sen has closed the case. Type giveup and start the lab again; the records will be new.'
if [[ $(wc -l < "$tries") -ge 2 ]]; then echo "$closed"; exit 1; fi
if [[ ${given[0]} != "${answer[0]}" || ${given[1]} != "${answer[1]}" ]]; then
  accused="${given[0]} | ${given[1]}"
  grep -Fx -- "$accused" "$tries" >/dev/null || printf '%s\n' "$accused" >> "$tries"
  if [[ $(wc -l < "$tries") -ge 2 ]]; then echo "$closed"; exit 1; fi
  # A question, not a direction: it says what is unproven, never where to look.
  if [[ ${given[1]} != "${answer[1]}" ]]; then question='Was that money really owed to nobody?'
  elif [[ ${given[0]} == "${answer[2]}" ]]; then question='It is their laptop. Were they their hands?'
  else question='It could be them. Could they have touched that laptop at that very minute?'; fi
  echo "Sen: \"$question\" (one try left)"; exit 1
fi
printf '%s\n' \
  "Inspector Sen closed the file on ${answer[0]}." \
  "Having paid out ${answer[1]}, they stayed at the laptop to check they were being paid for the time." \
  'The windbreak was found holding up a tomato plant.' \
  'The desk has a new form, which makes this impossible.' \
  'The password is still on the sticker.'
