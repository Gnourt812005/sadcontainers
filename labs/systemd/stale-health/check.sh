#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Counts new OK lines for up to ~9 s and stops early once it sees two.
# The fixed timer (every 2 s) gives two in about 4 s; a fix that fails
# keeps polling until the deadline.
log=/var/log/healthd/status.log
[[ -f $log ]] || { echo "the status log is missing"; exit 1; }
systemctl is-active --quiet healthd.timer || { echo "healthd.timer is not active"; exit 1; }
before=$(grep -c ' OK$' "$log" || true)
for _ in $(seq 1 18); do
  sleep 0.5
  now=$(grep -c ' OK$' "$log" || true)
  (( now - before >= 2 )) && exit 0
done
echo "fewer than 2 new OK lines in 9 s (last OK line: $(grep ' OK$' "$log" | tail -n 1 || true))"
exit 1
