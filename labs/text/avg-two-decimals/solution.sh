#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# awk handles decimals; shell arithmetic only does integers. Skip the header
# and the blank line, and print with two decimals.
awk -F, 'NR > 1 && $2 ~ /^[0-9]/ { s += $2; n++ } END { printf "%.2f\n", s / n }' \
  /srv/meter/readings.csv > /home/learner/answer.txt
chown learner:learner /home/learner/answer.txt
