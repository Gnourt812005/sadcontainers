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
  echo 'Wrong format; expected keys: culprit, missing_seal, exit_pass.'; exit 1
fi
# Normalize whitespace and CR without accepting duplicate or unknown keys.
parsed=$(awk '
  {gsub(/\r/,""); sub(/^[[:space:]]+/,""); sub(/[[:space:]]+$/,""); if($0=="") next
   pos=index($0,":"); if(!pos) {bad=1;next}
   k=substr($0,1,pos-1); v=substr($0,pos+1); sub(/[[:space:]]+$/, "",k); sub(/^[[:space:]]+/,"",v); sub(/[[:space:]]+$/, "",v)
   if((k!="culprit" && k!="missing_seal" && k!="exit_pass") || seen[k]++ || v=="") bad=1
   val[k]=v; count++}
  END {if(bad || count!=3 || !seen["culprit"] || !seen["missing_seal"] || !seen["exit_pass"]) exit 1; print val["culprit"]; print val["missing_seal"]; print val["exit_pass"]}' "$verdict") || { echo 'Wrong format; expected keys: culprit, missing_seal, exit_pass.'; exit 1; }
investigate() {
  # Follow exact identifiers and reject ambiguous links at each step.
  seal=$(comm -23 <(sort "$case_dir/yard/loaded.seals") <(sort "$case_dir/yard/returned.seals"))
  [[ $(printf '%s\n' "$seal" | wc -l) -eq 1 && -n $seal ]] || return 1
  day=$(sed -n 's/^Evidence date: //p' "$case_dir/yard/shift.txt")
  [[ -n $day && $day != *$'\n'* ]] || return 1
  cart=$(awk -v s="$seal" -v d="$day" 'BEGIN{RS="";FS="\n"} $1=="seal="s && $2=="date="d {sub(/^cart=/,"",$3);print $3}' "$case_dir/dispatch/north.txt" "$case_dir/dispatch/south.txt" "$case_dir/dispatch/annex.txt")
  [[ -n $cart && $cart != *$'\n'* ]] || return 1
  pass=$(awk -v d="$day" -v c="$cart" 'index($1,d "T")==1 && $2=="cart="c && $3=="action=OUT" {sub(/^pass=/,"",$4);print $4}' "$case_dir/gates/events.log")
  [[ -n $pass && $pass != *$'\n'* ]] || return 1
  pass_data=$(awk -v p="$pass" 'BEGIN{RS="";FS="\n"} $1=="Pass="p {sub(/^Badge=/,"",$2);sub(/^Permit=/,"",$3);print $2 " " $3}' "$case_dir/office/passes/main.txt" "$case_dir/office/passes/annex.txt")
  [[ -n $pass_data && $pass_data != *$'\n'* ]] || return 1
  read -r badge permit <<< "$pass_data"
  permit_data=$(awk -v p="$permit" 'BEGIN{RS="";FS="\n"} $1=="Permit="p {print $2 " " $3 " " $4}' "$case_dir/office/permits.txt")
  [[ -n $permit_data && $permit_data != *$'\n'* ]] || return 1
  [[ $permit_data != "Valid_date=$day Seal=$seal State=ACTIVE" ]] || return 1
  name=$(awk -v b="$badge" 'BEGIN{RS="";FS="\n"} $1=="Badge="b {sub(/^Name=/,"",$2);print $2}' "$case_dir/office/staff.txt")
  [[ -n $name && $name != *$'\n'* ]] || return 1
  printf '%s\n' "$name" "$seal" "$pass"
}
if ! result=$(investigate); then
  echo 'Case records altered or missing; reset the lab.'; exit 1
fi
if [[ $parsed != "$result" ]]; then echo 'The verdict is not supported by the case record.'; exit 1; fi
mapfile -t answer <<< "$result"
printf '%s\n' \
  "Inspector Sen closed the file on ${answer[0]}." \
  "Seal ${answer[1]} left the yard under pass ${answer[2]}." \
  'The permit belonged to another crate; the office records supplied the name.' \
  'The moon turned up inside the festival cake tent.' \
  'Apparently someone wanted more atmosphere at the party.' \
  'The cake committee insists the moon was not on its menu.'
