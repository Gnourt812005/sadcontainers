#!/usr/bin/env bash
# SPOILER: from the complaints to the silent radio, the way a player would go.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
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
  printf 'culprit: %s\nchanged_at: %s\n' "$name" "$at"
}
verdict=$(investigate)
printf '%s\n' "$verdict" > /home/learner/verdict.txt
chown learner:learner /home/learner/verdict.txt
