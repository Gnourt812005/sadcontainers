#!/usr/bin/env bash
# SPOILER: independently rank the unchanged source and compare the complete report.
set -euo pipefail
export LC_ALL=C
source_file=/srv/operations/transcript.txt
report=/home/learner/message-ranking.tsv
[[ -f $source_file ]] || { echo 'transcript is missing'; exit 1; }
[[ $(sha256sum "$source_file" | cut -d ' ' -f 1) == 3cdd75d54413991b5671d6469090b4ad1dcff57d9a84ffb6b3ef0da000a09272 ]] || { echo 'transcript has changed'; exit 1; }
[[ -f $report ]] || { echo 'ranking is missing'; exit 1; }
expected=$(mktemp)
trap 'rm -f "$expected"' EXIT
# Count only the third field; the regex admits apostrophes solely inside a word.
sed "s/’/'/g" "$source_file" | awk -F '|' '
  { s = tolower($3); while (match(s, /[a-z]+('\''[a-z]+)*/)) {
      count[substr(s, RSTART, RLENGTH)]++; s = substr(s, RSTART + RLENGTH)
    } }
  END { for (word in count) printf "%s\t%d\n", word, count[word] }
' | sort -t "$(printf '\t')" -k2,2nr -k1,1 | head -n 6 > "$expected"
cmp -s "$expected" "$report" || { echo 'ranking does not match the six required rows'; exit 1; }
echo 'ranking matches the transcript'
