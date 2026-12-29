#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# The expected answer is recomputed from the live tree on every run; it is never stored
# anywhere the learner can read. Only the bare name is kept (root-only), and find does the rest.
state=/var/lib/lab-find/target
[[ -r $state ]] || { echo "lab state is missing: reset the lab"; exit 1; }
target=$(cat "$state")

mapfile -t hits < <(find /srv/archive -type f -name "$target" 2>/dev/null)
(( ${#hits[@]} == 1 )) || { echo "the file named $target is not in /srv/archive any more"; exit 1; }

answer=/home/learner/answer.txt
[[ -f $answer ]] || { echo "no answer file at $answer"; exit 1; }
# Whole file, not just the first line: listing the decoy under the target still fails.
got=$(sed 's/[[:space:]]*$//' "$answer")
# Exact string match: a relative path, a look-alike name or a path to another file all fail.
[[ $got == "${hits[0]}" ]] || { echo "answer is '$got', which is not the path of the $target file"; exit 1; }
