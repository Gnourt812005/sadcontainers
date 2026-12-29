#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
log=/var/log/shop/access.log
ans=/home/learner/answer.txt

# Recompute the expected count from the log on every run; the answer is never stored.
# Split on the double quote: the request sits between quotes, so the status is the
# first number after the closing quote, whatever spaces the request contains.
expected=$(awk -F'"' '{ split($3, f, " "); if (f[1] + 0 >= 500 && f[1] + 0 <= 599) n++ } END { print n + 0 }' "$log")

[[ -f $ans ]] || { echo "no answer file at $ans"; exit 1; }
got=$(cat "$ans")
[[ $got =~ ^[0-9]+$ ]] || { echo "the answer must be digits only"; exit 1; }
# Don't print the expected value on failure: that would hand the learner the answer.
[[ $got == "$expected" ]] || { echo "the count in $ans is not the right one"; exit 1; }
