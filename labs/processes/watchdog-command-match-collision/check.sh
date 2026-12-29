#!/usr/bin/env bash
# SPOILER: exercise steady progress and recovery, not just service status.
set -uo pipefail
fail() { echo "$1"; exit 1; }
stopped_pid=''
trap '[[ -z $stopped_pid ]] || kill -CONT "$stopped_pid" 2>/dev/null || true' EXIT
systemctl is-active --quiet dispatch-watchdog.service || fail 'the watchdog is not active'
systemctl is-active --quiet dispatch-diagnostic.service || fail 'the diagnostic companion is not active'
helper=$(systemctl show -p MainPID --value dispatch-diagnostic.service)
[[ $helper =~ ^[1-9][0-9]*$ ]] && kill -0 "$helper" 2>/dev/null || fail 'the diagnostic companion is not running'
systemctl restart dispatch-worker.service || fail 'the worker could not restart'
worker=$(systemctl show -p MainPID --value dispatch-worker.service)
invocation=$(systemctl show -p InvocationID --value dispatch-worker.service)
[[ $worker =~ ^[1-9][0-9]*$ && -n $invocation ]] || fail 'the worker is not running'
# Wait for a fresh instance to finish initializing, rather than trusting an old count.
ready=0
for ((i=0; i<15; i++)); do
  if [[ -s /run/dispatch/progress.$worker ]]; then ready=1; break; fi
  sleep 0.2
done
(( ready )) || fail 'the worker did not begin completing jobs'
read -r before < "/run/dispatch/progress.$worker" || fail 'cannot read worker progress'
# Four watchdog intervals must pass with the same service invocation.
sleep 3.1
[[ $(systemctl show -p InvocationID --value dispatch-worker.service) == "$invocation" ]] || fail 'the worker restarted during normal operation'
read -r after < "/run/dispatch/progress.$worker" || fail 'worker progress disappeared'
[[ $before =~ ^[0-9]+$ && $after =~ ^[0-9]+$ ]] && (( after > before )) || fail 'completed jobs did not advance'
kill -STOP "$worker" 2>/dev/null || fail 'could not inject a worker stall'
stopped_pid=$worker
recovered=0
for ((i=0; i<22; i++)); do
  new_invocation=$(systemctl show -p InvocationID --value dispatch-worker.service)
  new_pid=$(systemctl show -p MainPID --value dispatch-worker.service)
  if [[ -n $new_invocation && $new_invocation != "$invocation" && $new_pid =~ ^[1-9][0-9]*$ && -s /run/dispatch/progress.$new_pid ]]; then
    recovered=1
    break
  fi
  sleep 0.2
done
(( recovered )) || fail 'the stalled worker did not recover'
[[ $(systemctl show -p MainPID --value dispatch-diagnostic.service) == "$helper" ]] && kill -0 "$helper" 2>/dev/null || fail 'the diagnostic companion did not remain alive'
systemctl is-active --quiet dispatch-watchdog.service || fail 'the watchdog is not active'
echo 'worker progress and stall recovery are healthy'
