#!/usr/bin/env bash
# SPOILER: from the diary to the till, the way a player would go.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/quiet-yard
investigate() {
  # Each step must leave exactly one answer, or the records are not intact.
  one() { [[ -n $1 && $1 != *$'\n'* ]]; }
  day=$(sed -n 's/^Inspector Sen, //p' "$case_dir/note.txt"); one "$day" || return 1
  # Diary: the entry about the empty bay names the clubs and the watch.
  entry=$(awk -v d="$day" 'BEGIN{RS=""} index($0,d)==1 && /is empty\. The moon/ {gsub(/\n/," "); print}' "$case_dir/yard/diary.txt"); one "$entry" || return 1
  club1=$(sed -E 's/.*one from the ([a-z]+) club and.*/\1/' <<< "$entry")
  club2=$(sed -E 's/.*and one from the ([a-z]+) club\..*/\1/' <<< "$entry")
  watch=$(sed -E 's/.* club\. (.*) was on watch.*/\1/' <<< "$entry" | tr 'A-Z ' 'a-z-')
  # Statement: half a plate, a colour, a time, a height.
  seen=$(tr '\n' ' ' < "$case_dir/statements/$watch.txt")
  plate=$(sed -E 's/.*began with ([A-Z]+) and ended in ([0-9]).*/\1-[0-9]*\2/' <<< "$seen")
  # Gate: which such plates left in that hour? Garage: which of them is green?
  vans=$(grep -E "^02:.. +OUT +$plate\$" "$case_dir/gate/$day.txt" | awk '{print $3}') || return 1
  van=$(while read -r p; do grep -A 2 "^Plate: *$p\$" "$case_dir/garage/vehicles.txt" | grep '^Colour: *green$' >/dev/null && echo "$p"; done <<< "$vans" || true); one "$van" || return 1
  left=$(grep "^02:.. *OUT *$van\$" "$case_dir/gate/$day.txt" | cut -c1-5); one "$left" || return 1
  # Both clubs, taller than the lamp, left-handed.
  suspects=$(comm -12 <(sort "$case_dir/clubs/$club1.txt") <(sort "$case_dir/clubs/$club2.txt") | while read -r p; do
    grep -A 3 "^Name: *$p\$" "$case_dir/staff/cards.txt" | awk -v p="$p" '/^Height:/ && $2>185 {t=1} /^Writes:/ && $2=="left" {l=1} END {if(t && l) print p}'
  done)
  [[ $(wc -l <<< "$suspects") -eq 2 ]] || return 1
  # Same alibi twice: whom did the till see within a few minutes of the van?
  name=$(while read -r p; do
    awk -v p="$p" -v at="$left" 'function m(t) {return substr(t,1,2)*60+substr(t,4,2)} substr($0,length($0)-length(p))==" " p && m($1)-m(at)<=10 && m(at)-m($1)<=10 {ok=1} END {if(!ok) print p}' "$case_dir/canteen/$day.txt"
  done <<< "$suspects"); one "$name" || return 1
  printf 'culprit: %s\nvan: %s\n' "$name" "$van"
}
verdict=$(investigate)
printf '%s\n' "$verdict" > /home/learner/verdict.txt
chown learner:learner /home/learner/verdict.txt
