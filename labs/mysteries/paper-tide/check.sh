#!/usr/bin/env bash
# SPOILER: verify the records and reconstruct the supported verdict.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
manifest=/var/lib/sadcontainers/paper-tide/manifest
verdict=/home/learner/verdict.txt
if [[ ! -f $manifest ]] || ! (cd "$case_dir" && sha256sum -c "$manifest" >/dev/null 2>&1); then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
if [[ ! -f $verdict ]]; then echo 'Verdict file missing.'; exit 1; fi
if [[ -L $verdict ]] || [[ $(wc -c < "$verdict") -gt 1024 ]]; then
  echo 'Wrong format; expected keys: culprit, changed_at.'; exit 1
fi
# Normalize whitespace and CR without accepting duplicate or unknown keys.
parsed=$(awk '
  {gsub(/\r/,""); sub(/^[[:space:]]+/,""); sub(/[[:space:]]+$/,""); if($0=="") next
   pos=index($0,":"); if(!pos) {bad=1;next}
   k=substr($0,1,pos-1); v=substr($0,pos+1); sub(/[[:space:]]+$/, "",k); sub(/^[[:space:]]+/,"",v); sub(/[[:space:]]+$/, "",v)
   if((k!="culprit" && k!="changed_at") || seen[k]++ || v=="") bad=1
   val[k]=v; count++}
  END {if(bad || count!=2) exit 1; print val["culprit"]; print val["changed_at"]}' "$verdict") || { echo 'Wrong format; expected keys: culprit, changed_at.'; exit 1; }
investigate() {
  # Each step must leave exactly one answer, or the records are not intact.
  one() { [[ -n $1 && $1 != *$'\n'* ]]; }
  day=$(sed -n 's/^Inspector Sen, //p' "$case_dir/note.txt"); one "$day" || return 1
  # Complaints: the stall that hears about counter zero most often.
  stall=$(grep -i 'counter zero' "$case_dir/complaints/book.txt" | awk '{print $2}' | sort | uniq -c | sort -rn | awk 'NR==1 {print $2}'); one "$stall" || return 1
  # Kiosk roll: the save, and the card, just before the first wrong ticket.
  before=$(sed '/counter 0$/q' "$case_dir/kiosks/$stall.txt" | tail -n 8)
  at=$(awk '/settings saved/ {t=$1} END {print t}' <<< "$before"); one "$at" || return 1
  colour=$(awk '/panel opened/ {t=$4} END {print t}' <<< "$before"); one "$colour" || return 1
  # Card book: who had that card out at that minute?
  holder=$(tr -d '\r' < "$case_dir/cards/book.txt" | tr 'A-Z' 'a-z' | sed 's/ *| */|/g' |
    awk -F '|' -v c="$colour card" -v t="${at%:*}" '$3==c && $1<=t {h=($2=="out" ? $4 : "")} END {print h}'); one "$holder" || return 1
  # The holder lent it on: a bandaged thumb, and a job sheet for that hour.
  grep 'fresh bandage on one thumb' "$case_dir/statements/${holder// /-}.txt" >/dev/null || return 1
  crew=$(awk -v d="$day" -v k="$stall" -v t="${at%:*}" '
    FNR==1 {date=$2} /^Kiosk:/ {kiosk=$2} /^Time:/ {from=$2; to=$4}
    /^Crew:/ && date==d && kiosk==k && from<=t && t<=to {print $2}' "$case_dir"/job-sheets/*.txt); one "$crew" || return 1
  suspects=$(awk -v t="${at%:*}" '$1<=t && /thumb, bandage/ {print $2 " " $3}' "$case_dir/first-aid/book.txt" | sort -u |
    comm -12 - <(sort "$case_dir/crews/$crew.txt"))
  [[ $(wc -l <<< "$suspects") -eq 3 ]] || return 1
  # Radio: the change was saved within a minute of a call. Who did not answer?
  call=${at%:*}
  name=$(comm -23 <(echo "$suspects") <(sed -n "s/^$call  \(.*\): .*/\1/p" "$case_dir/radio/$day.txt" | sort)); one "$name" || return 1
  printf '%s\n' "$name" "$at" "$holder"
}
if ! result=$(investigate); then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
mapfile -t answer <<< "$result"
mapfile -t given <<< "$parsed"

# Two wrong accusations close the case, so guessing through a short list does
# not work. Only a new, complete verdict counts: checking the same one again,
# or one with a missing line, costs nothing.
tries=/var/lib/sadcontainers/paper-tide/tries
touch "$tries"
closed='Two wrong accusations: Sen has closed the case. Type giveup and start the lab again; the records will be new.'
if [[ $(wc -l < "$tries") -ge 2 ]]; then echo "$closed"; exit 1; fi
if [[ ${given[0]} != "${answer[0]}" || ${given[1]} != "${answer[1]}" ]]; then
  accused="${given[0]} | ${given[1]}"
  grep -Fx -- "$accused" "$tries" >/dev/null || printf '%s\n' "$accused" >> "$tries"
  if [[ $(wc -l < "$tries") -ge 2 ]]; then echo "$closed"; exit 1; fi
  # A question, not a direction: it says what is unproven, never where to look.
  if [[ ${given[1]} != "${answer[1]}" ]]; then question='Is that when it was done, or when somebody noticed?'
  elif [[ $(tr 'A-Z' 'a-z' <<< "${given[0]}") == "${answer[2]}" ]]; then question='Their name is in the book. Was the card still in their pocket?'
  else question='It could be them. What were they doing at that very minute?'; fi
  echo "Sen: \"$question\" (one try left)"; exit 1
fi
printf '%s\n' \
  "Inspector Sen closed the file on ${answer[0]}." \
  "The change was saved at ${answer[1]}. The radio called, and for once nobody was bored enough to answer." \
  'The idea was to shorten the queue by removing its destination.' \
  'It worked, in the sense that nobody arrived.' \
  'The market has since asked for a counter zero. It would be very popular.'
