#!/usr/bin/env bash
# SPOILER: writes a random meter export. Runs as root inside the lab via stdin.
set -euo pipefail

mkdir -p /srv/meter
f=/srv/meter/readings.csv
rm -f /home/learner/answer.txt

# Re-roll until the exact mean is not a rounding tie. A mean ending exactly in
# half a cent has two "correct" two-decimal answers, so the check would be unfair.
# Values are kept in integer cents so bash arithmetic can test for the tie.
while :; do
  n=$(( 40 + RANDOM % 30 ))
  sum=0
  {
    echo "timestamp,reading"
    for i in $(seq 1 "$n"); do
      cents=$(( RANDOM % 50000 ))
      sum=$(( sum + cents ))
      printf '2026-12-01T%02d:%02d,%d.%02d\n' $(( i / 60 )) $(( i % 60 )) $(( cents / 100 )) $(( cents % 100 ))
    done
    # The export ends with a blank line, as the meter's writer always does.
    echo
  } > "$f"
  # The mean in cents is sum/n; it is a tie when 2*sum/n is an odd integer.
  (( (2 * sum) % n == 0 && ((2 * sum) / n) % 2 == 1 )) || break
done

chmod 644 "$f"
