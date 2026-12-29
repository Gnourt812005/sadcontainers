#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# The expected word is recomputed from the folder on every run, never stored.
export LC_ALL=C
src=/srv/letters
a=/home/learner/answer.txt
[[ -f $a ]] || { echo "~/answer.txt does not exist"; exit 1; }

# Normalise line endings in a scratch copy so CRLF-only decoys compare equal.
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
for f in "$src"/*.txt; do tr -d '\r' < "$f" > "$work/$(basename "$f")"; done
cd "$work"

# Exactly one copy must be alone in its hash group: that is the edited one.
[[ $(md5sum *.txt | sort | uniq -w32 -u | wc -l) == 1 ]] || { echo "could not single out one odd copy"; exit 1; }
odd=$(md5sum *.txt | sort | uniq -w32 -u | awk '{print $2}')
normal=$(md5sum *.txt | sort | uniq -w32 -D | awk '{print $2}' | head -1)
[[ -n $normal ]] || { echo "the folder no longer has matching copies to compare"; exit 1; }

# The expected answer is the one word the odd copy has and the normal copy lacks.
words() { tr -s '[:space:]' '\n' < "$1" | sort -u; }
expected=$(comm -13 <(words "$normal") <(words "$odd") | tr -d '\n')
[[ -n $expected ]] || { echo "could not work out the added word"; exit 1; }

# $(cat) drops the trailing newline; extra words, spaces or other text are wrong.
got=$(cat "$a")
[[ $got == "$expected" ]] || { echo "the answer does not match the word added to the odd copy"; exit 1; }
