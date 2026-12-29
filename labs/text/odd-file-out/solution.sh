#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# 1. Line endings: some copies are CRLF, so plain md5sum would call them different.
#    Normalise them in a scratch copy and leave the originals alone.
# 2. Group by hash: the copy alone in its group is the edited one.
# 3. Compare word lists: the word only the edited copy has is the answer.
set -euo pipefail
export LC_ALL=C
src=/srv/letters
work=$(mktemp -d)
for f in "$src"/*.txt; do tr -d '\r' < "$f" > "$work/$(basename "$f")"; done
cd "$work"
odd=$(md5sum *.txt | sort | uniq -w32 -u | awk '{print $2}')
normal=$(md5sum *.txt | sort | uniq -w32 -D | awk '{print $2}' | head -1)
words() { tr -s '[:space:]' '\n' < "$1" | sort -u; }
comm -13 <(words "$normal") <(words "$odd") | tr -d '\n' > /home/learner/answer.txt
chown learner:learner /home/learner/answer.txt
rm -rf "$work"
