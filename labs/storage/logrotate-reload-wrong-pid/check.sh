#!/usr/bin/env bash
# SPOILER: exercise rotations and inspect every process in the service cgroup.
set -euo pipefail
fail() { echo "$1"; exit 1; }
unit=telemetry-writer.service
log=/var/log/telemetry/events.log
systemctl is-active --quiet "$unit" || fail 'telemetry service is not active'
pid=$(systemctl show -p MainPID --value "$unit")
[[ $pid =~ ^[1-9][0-9]*$ ]] || fail 'telemetry writer has no main process'
cgroup=$(systemctl show -p ControlGroup --value "$unit")
[[ -n $cgroup && -d /sys/fs/cgroup$cgroup ]] || fail 'telemetry service cgroup is unavailable'

for cycle in 1 2; do
  # Ensure even an empty log rotates; the probe must come from the writer afterward.
  marker="rotation-$(cat /proc/sys/kernel/random/uuid)"
  printf '%s\n' "$marker" >> "$log" || fail 'current log is unavailable'
  logrotate -f -s /run/telemetry/logrotate.status /etc/logrotate.d/telemetry-writer >/dev/null 2>&1 || fail 'log rotation failed'
  [[ -f $log.1 ]] && grep -Fxq "$marker" "$log.1" || fail 'rotation did not retain the previous log'
  token="probe-$(cat /proc/sys/kernel/random/uuid)"
  printf '%s\n' "$token" > /run/telemetry/probe
  kill -USR1 "$pid" 2>/dev/null || fail 'telemetry writer is not responding'
  found=0
  for _ in {1..16}; do
    if [[ -f $log ]] && grep -Fxq "$token" "$log"; then found=1; break; fi
    sleep 0.25
  done
  (( found )) || fail 'new records did not reach the current log'
  systemctl is-active --quiet "$unit" || fail 'telemetry service stopped'
  [[ $(systemctl show -p MainPID --value "$unit") == "$pid" ]] || fail 'telemetry writer restarted during rotation'
  while IFS= read -r procfile; do
    while IFS= read -r member; do
      for fd in /proc/"$member"/fd/*; do
        target=$(readlink "$fd" 2>/dev/null || :)
        [[ $target != /var/log/telemetry/*' (deleted)' ]] || fail 'a service process holds a deleted telemetry log'
      done
    done < "$procfile"
  done < <(find "/sys/fs/cgroup$cgroup" -name cgroup.procs -type f)
done
rm -f /run/telemetry/probe
