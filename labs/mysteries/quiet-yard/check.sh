#!/usr/bin/env bash
# SPOILER: verify the records and reconstruct the supported verdict.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/quiet-yard
manifest=/var/lib/sadcontainers/quiet-yard/manifest
verdict=/home/learner/verdict.txt
if [[ ! -f $manifest ]] || ! (cd "$case_dir" && sha256sum -c "$manifest" >/dev/null 2>&1); then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
if [[ ! -f $verdict ]]; then echo 'Verdict file missing.'; exit 1; fi
if [[ -L $verdict ]] || [[ $(wc -c < "$verdict") -gt 1024 ]]; then
  echo 'Wrong format; expected keys: culprit, van.'; exit 1
fi
# Normalize whitespace and CR without accepting duplicate or unknown keys.
parsed=$(awk '
  {gsub(/\r/,""); sub(/^[[:space:]]+/,""); sub(/[[:space:]]+$/,""); if($0=="") next
   pos=index($0,":"); if(!pos) {bad=1;next}
   k=substr($0,1,pos-1); v=substr($0,pos+1); sub(/[[:space:]]+$/, "",k); sub(/^[[:space:]]+/,"",v); sub(/[[:space:]]+$/, "",v)
   if((k!="culprit" && k!="van") || seen[k]++ || v=="") bad=1
   val[k]=v; count++}
  END {if(bad || count!=2) exit 1; print val["culprit"]; print val["van"]}' "$verdict") || { echo 'Wrong format; expected keys: culprit, van.'; exit 1; }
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
  printf '%s\n' "$name" "$van"
}
if ! result=$(investigate); then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
mapfile -t answer <<< "$result"
mapfile -t given <<< "$parsed"

# Two wrong accusations close the case, so guessing through a short list does
# not work. Only a new, complete verdict counts: checking the same one again,
# or one with a missing line, costs nothing.
tries=/var/lib/sadcontainers/quiet-yard/tries
touch "$tries"
closed='Two wrong accusations: Sen has closed the case. Type giveup and start the lab again; the records will be new.'
if [[ $(wc -l < "$tries") -ge 2 ]]; then echo "$closed"; exit 1; fi
if [[ $parsed != "$result" ]]; then
  accused="${given[0]} | ${given[1]}"
  grep -Fx -- "$accused" "$tries" >/dev/null || printf '%s\n' "$accused" >> "$tries"
  if [[ $(wc -l < "$tries") -ge 2 ]]; then echo "$closed"; exit 1; fi
  # A question, not a direction: it says what is unproven, never where to look.
  if [[ ${given[1]} != "${answer[1]}" ]]; then question='Is that really the van that was seen?'
  else question='It could be them. What do they say about that night?'; fi
  echo "Sen: \"$question\" (one try left)"; exit 1
fi
printf '%s\n' \
  "Inspector Sen closed the file on ${answer[0]}." \
  "Van ${answer[1]} was still full of moon." \
  'There was soup in the canteen that night, but not for everyone who said so.' \
  'The moon was already up behind the cake tent, for atmosphere.' \
  'Sen let it stay until morning. It is what moons do.'
