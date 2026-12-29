#!/usr/bin/env bash
# SPOILER: create an authenticated replica following a retired primary.
set -euo pipefail

install -d -m 755 /etc/redis/lab /var/lib/redis-lab/{active,retired,replica}
for instance in active retired replica; do
  cat > "/etc/systemd/system/redis-lab-$instance.service" <<UNIT
[Unit]
Description=Redis $instance instance
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/redis-server /etc/redis/lab/$instance.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
done
cat > /etc/redis/lab/active.conf <<'CONF'
bind 127.0.0.1
port 7412
protected-mode yes
daemonize no
dir /var/lib/redis-lab/active
appendonly yes
appendfsync always
save ""
requirepass harbor-active-47
repl-diskless-sync-delay 0
CONF
cat > /etc/redis/lab/retired.conf <<'CONF'
bind 127.0.0.1
port 7411
protected-mode yes
daemonize no
dir /var/lib/redis-lab/retired
appendonly yes
appendfsync always
save ""
requirepass harbor-archive-19
repl-diskless-sync-delay 0
CONF
cat > /etc/redis/lab/replica.conf <<'CONF'
bind 127.0.0.1
port 7413
protected-mode yes
daemonize no
dir /var/lib/redis-lab/replica
appendonly yes
appendfsync always
save ""
requirepass harbor-reader-68
replicaof 127.0.0.1 7411
masterauth harbor-archive-19
CONF
chmod 600 /etc/redis/lab/*.conf
systemctl daemon-reload
systemctl enable --now redis-lab-active.service redis-lab-retired.service
for endpoint in 7412:harbor-active-47 7411:harbor-archive-19; do
  port=${endpoint%%:*}; password=${endpoint#*:}
  for attempt in {1..40}; do
    [[ $(redis-cli -p "$port" -a "$password" --no-auth-warning PING 2>/dev/null || true) == PONG ]] && break
    sleep 0.1
  done
  [[ $(redis-cli -p "$port" -a "$password" --no-auth-warning PING 2>/dev/null || true) == PONG ]]
done
redis-cli -p 7412 -a harbor-active-47 --no-auth-warning SET inventory:cedar 18 >/dev/null
redis-cli -p 7412 -a harbor-active-47 --no-auth-warning SET inventory:maple 42 >/dev/null
redis-cli -p 7412 -a harbor-active-47 --no-auth-warning SET inventory:willow 7 >/dev/null
redis-cli -p 7411 -a harbor-archive-19 --no-auth-warning SET inventory:cedar 11 >/dev/null
systemctl enable --now redis-lab-replica.service
