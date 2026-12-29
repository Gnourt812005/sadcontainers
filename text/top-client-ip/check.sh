#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
log=/var/log/webshop/access.log
answer=/home/learner/busiest-client.txt
[[ -f $answer ]] || { echo "no answer file at $answer"; exit 1; }

# Work out the truth from the log itself, so the answer is never stored anywhere.
# Strip leading spaces first: the log has padded lines, and a plain cut on a space
# would take an empty field for those.
expected=$(awk '{ sub(/^[ \t]+/, ""); print $1 }' "$log" | sort | uniq -c | sort -k1,1nr -k2,2 | awk 'NR == 1 { print $2 }')
[[ -n $expected ]] || { echo "internal error: could not work out the busiest client from $log"; exit 1; }

got=$(tr -d '[:space:]' < "$answer")
[[ $got == "$expected" ]] || { echo "the answer file does not hold the IP that made the most requests"; exit 1; }
