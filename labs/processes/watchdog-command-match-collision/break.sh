#!/usr/bin/env bash
# SPOILER: installs a watchdog that confuses a companion with the worker.
set -euo pipefail

mkdir -p /usr/local/libexec /run/dispatch
cat > /usr/local/libexec/queue-worker <<'S'
#!/usr/bin/env bash
mkdir -p /run/dispatch
# The worker loads its queue before it can complete any jobs.
sleep 1.5
count=0
while :; do
  count=$((count + 1))
  echo "$count" > /run/dispatch/completed
  echo "$count" > "/run/dispatch/progress.$$.tmp"
  mv "/run/dispatch/progress.$$.tmp" "/run/dispatch/progress.$$"
  sleep 0.2
done
S
cat > /usr/local/libexec/queue-worker-diagnostic <<'S'
#!/usr/bin/env bash
while :; do sleep 60; done
S
cat > /usr/local/libexec/dispatch-watchdog <<'S'
#!/usr/bin/env bash
last=''
stale=0
while :; do
  pid=$(pgrep -fo 'queue-worker' || true)
  count=''
  if [[ -n $pid && -r /run/dispatch/progress.$pid ]]; then
    read -r count < "/run/dispatch/progress.$pid" || true
  fi
  if [[ -z $count || $count == "$last" ]]; then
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
chmod 755 /usr/local/libexec/queue-worker /usr/local/libexec/queue-worker-diagnostic /usr/local/libexec/dispatch-watchdog
cat > /etc/systemd/system/dispatch-diagnostic.service <<'S'
[Unit]
Description=Dispatch queue diagnostic companion
[Service]
ExecStart=/usr/local/libexec/queue-worker-diagnostic
Restart=always
[Install]
WantedBy=multi-user.target
S
cat > /etc/systemd/system/dispatch-worker.service <<'S'
[Unit]
Description=Dispatch queue worker
[Service]
ExecStart=/usr/local/libexec/queue-worker
TimeoutStopSec=0.5s
Restart=always
[Install]
WantedBy=multi-user.target
S
cat > /etc/systemd/system/dispatch-watchdog.service <<'S'
[Unit]
Description=Dispatch queue watchdog
After=dispatch-worker.service dispatch-diagnostic.service
[Service]
ExecStart=/usr/local/libexec/dispatch-watchdog
Restart=always
[Install]
WantedBy=multi-user.target
S
systemctl daemon-reload
systemctl enable --now dispatch-diagnostic.service
systemctl enable --now dispatch-worker.service
systemctl enable --now dispatch-watchdog.service
