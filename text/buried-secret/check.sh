#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
f=/home/learner/answer.txt
[[ -f $f ]] || { echo "no answer file at $f"; exit 1; }
# Compare hashes, not the word itself: the word lives only in the learner's answer file.
want=$(cat /var/lib/lab-buried-secret/expected.md5)
# $(<file) drops trailing newlines, so the word passes with or without one.
got=$(printf "%s\n" "$(<"$f")" | md5sum | cut -d" " -f1)
[[ $got == "$want" ]] || { echo "the answer file does not hold the expected word"; exit 1; }
