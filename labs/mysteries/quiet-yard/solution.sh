#!/usr/bin/env bash
# SPOILER: follow the records from the count to the holder of the pass.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/quiet-yard
# Follow exact identifiers and reject ambiguous links at each step.
seal=$(comm -23 <(sort "$case_dir/yard/loaded.seals") <(sort "$case_dir/yard/returned.seals"))
[[ $(printf '%s\n' "$seal" | wc -l) -eq 1 && -n $seal ]] || exit 1
day=$(sed -n 's/^Evidence date: //p' "$case_dir/yard/shift.txt")
[[ -n $day && $day != *$'\n'* ]] || exit 1
cart=$(awk -v s="$seal" -v d="$day" 'BEGIN{RS="";FS="\n"} $1=="seal="s && $2=="date="d {sub(/^cart=/,"",$3);print $3}' "$case_dir/dispatch/north.txt" "$case_dir/dispatch/south.txt" "$case_dir/dispatch/annex.txt")
[[ -n $cart && $cart != *$'\n'* ]] || exit 1
pass=$(awk -v d="$day" -v c="$cart" 'index($1,d "T")==1 && $2=="cart="c && $3=="action=OUT" {sub(/^pass=/,"",$4);print $4}' "$case_dir/gates/events.log")
[[ -n $pass && $pass != *$'\n'* ]] || exit 1
pass_data=$(awk -v p="$pass" 'BEGIN{RS="";FS="\n"} $1=="Pass="p {sub(/^Badge=/,"",$2);sub(/^Permit=/,"",$3);print $2 " " $3}' "$case_dir/office/passes/main.txt" "$case_dir/office/passes/annex.txt")
[[ -n $pass_data && $pass_data != *$'\n'* ]] || exit 1
read -r badge permit <<< "$pass_data"
permit_data=$(awk -v p="$permit" 'BEGIN{RS="";FS="\n"} $1=="Permit="p {print $2 " " $3 " " $4}' "$case_dir/office/permits.txt")
[[ -n $permit_data && $permit_data != *$'\n'* ]] || exit 1
[[ $permit_data != "Valid_date=$day Seal=$seal State=ACTIVE" ]] || exit 1
name=$(awk -v b="$badge" 'BEGIN{RS="";FS="\n"} $1=="Badge="b {sub(/^Name=/,"",$2);print $2}' "$case_dir/office/staff.txt")
[[ -n $name && $name != *$'\n'* ]] || exit 1
printf 'culprit: %s\nmissing_seal: %s\nexit_pass: %s\n' "$name" "$seal" "$pass" > /home/learner/verdict.txt
chown learner:learner /home/learner/verdict.txt
