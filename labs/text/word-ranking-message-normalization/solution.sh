#!/usr/bin/env bash
# SPOILER: extract and normalize message words, then rank their counts.
set -euo pipefail
export LC_ALL=C
sed "s/’/'/g" /srv/operations/transcript.txt | awk -F '|' '
  { message = tolower($3)
    while (match(message, /[a-z]+('\''[a-z]+)*/)) {
      print substr(message, RSTART, RLENGTH)
      message = substr(message, RSTART + RLENGTH)
    }
  }
' | sort | uniq -c | awk '{printf "%s\t%d\n", $2, $1}' |
  sort -t "$(printf '\t')" -k2,2nr -k1,1 | head -n 6 > /home/learner/message-ranking.tsv
chown learner:learner /home/learner/message-ranking.tsv
