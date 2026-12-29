#!/usr/bin/env bash
# SPOILER: the reference answer. Runs as root inside the lab via stdin.
set -euo pipefail
# Quote-split the line, then match the status at the start of field 3: unlike $9, this
# still finds the status when the request line holds raw spaces.
awk -F'"' '$3 ~ /^ 5[0-9][0-9] / { n++ } END { print n + 0 }' /var/log/shop/access.log > /home/learner/answer.txt
chown learner:learner /home/learner/answer.txt
