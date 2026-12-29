#!/usr/bin/env bash
# SPOILER: monitor the service's actual main process and allow initialization.
set -euo pipefail
cat > /usr/local/libexec/dispatch-watchdog <<'S'
#!/usr/bin/env bash
last=''
last_pid=0
stale=0
grace=0
while :; do
  pid=$(systemctl show -p MainPID --value dispatch-worker.service)
  if [[ $pid != "$last_pid" ]]; then
    last_pid=$pid
    last=''
    stale=0
    grace=3
  fi
  count=''
  if [[ $pid != 0 && -r /run/dispatch/progress.$pid ]]; then
    read -r count < "/run/dispatch/progress.$pid" || true
  fi
  if (( grace > 0 )); then
    grace=$((grace - 1))
  elif [[ -z $count || $count == "$last" ]]; then
    stale=$((stale + 1))
  else
    stale=0
  fi
  last=$count
  if (( stale >= 2 )); then
    systemctl restart dispatch-worker.service
    stale=0
    last=''
  fi
  sleep 0.75
done
S
chmod 755 /usr/local/libexec/dispatch-watchdog
systemctl restart dispatch-watchdog.service
