#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
f=/srv/meter/readings.csv
a=/home/learner/answer.txt
[[ -f $f ]] || { echo "the readings file is missing"; exit 1; }
[[ -f $a ]] || { echo "~/answer.txt does not exist"; exit 1; }

# The expected value is computed here from the file itself, never stored:
# skip the header line, and skip blank lines (they have no reading).
expected=$(awk -F, 'NR > 1 && $2 ~ /^[0-9]/ { s += $2; n++ } END { if (n) printf "%.2f", s / n }' "$f")
[[ -n $expected ]] || { echo "could not compute the expected average"; exit 1; }

# $(cat) drops the trailing newline; anything else (spaces, 12.5, extra lines) is wrong.
got=$(cat "$a")
[[ $got == "$expected" ]] || { echo "answer is '$got', expected '$expected' (two decimals)"; exit 1; }
