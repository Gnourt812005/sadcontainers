#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
log=/var/lib/beacon/received.log
systemctl is-active --quiet beacon-feed || { echo "beacon-feed is not running"; exit 1; }

# Count what arrives in a short window (kept under the check time budget).
start=$(wc -l < "$log")
sleep 5
# Each message carries seq=N; inside the window they must be consecutive, and
# a broken pipe delivers only a trickle, so require a healthy minimum count.
tail -n +$((start + 1)) "$log" | awk -v need=300 '
  { split($1, kv, "="); s = kv[2] + 0 }
  NR == 1 { first = s }
  NR > 1 && s != prev + 1 { gap = 1 }
  { prev = s; n++ }
  END {
    if (n < need) { printf "only %d messages arrived in 5 s (need %d)\n", n, need; exit 1 }
    if (gap) { print "messages arrived out of order or with gaps"; exit 1 }
  }' || exit 1
