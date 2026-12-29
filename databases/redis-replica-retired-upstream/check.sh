#!/usr/bin/env bash
# SPOILER: exercise replication and persistence instead of trusting link status alone.
set -u
fail() { echo "$1"; exit 1; }
primary() { timeout 1 redis-cli --raw -p 7412 -a harbor-active-47 --no-auth-warning "$@" 2>/dev/null; }
replica() { timeout 1 redis-cli --raw -p 7413 -a harbor-reader-68 --no-auth-warning "$@" 2>/dev/null; }
retired() { timeout 1 redis-cli --raw -p 7411 -a harbor-archive-19 --no-auth-warning "$@" 2>/dev/null; }

# Restart both ends to require durable configuration and data.
systemctl restart redis-lab-active.service redis-lab-replica.service >/dev/null 2>&1 || fail 'Redis services could not be restarted'
[[ $(retired PING) == PONG ]] || fail 'the retired instance is not running'
for port in 7411 7412 7413; do
  [[ $(timeout 1 redis-cli --raw -p "$port" PING 2>/dev/null) == NOAUTH* ]] || fail 'authentication must remain enabled'
done
for pair in cedar:18 maple:42 willow:7; do
  key=${pair%%:*}; value=${pair#*:}
  [[ $(primary GET "inventory:$key") == "$value" ]] || fail 'authoritative records changed or are unavailable'
done

# A real upstream and link are needed, even if values have been copied manually.
limit=$((SECONDS + 8))
deadline=$((SECONDS + 4))
while :; do
  info=$(replica INFO replication || true)
  if [[ $info == *$'role:slave\r'* && $info == *$'master_port:7412\r'* && $info == *$'master_link_status:up\r'* ]]; then break; fi
  (( SECONDS < deadline && SECONDS < limit )) || fail 'replica is not connected to the active primary'
  sleep 0.2
done
for pair in cedar:18 maple:42 willow:7; do
  key=${pair%%:*}; value=${pair#*:}
  [[ $(replica GET "inventory:$key") == "$value" ]] || fail 'replica is missing authoritative records'
done

# A unique key makes cached or hard-coded answers insufficient.
key="lab:replication-check:$$:$RANDOM"
cleanup() { primary DEL "$key" >/dev/null 2>&1 || true; }
trap cleanup EXIT
wait_value() {
  local expected=$1 actual deadline=$((SECONDS + 4))
  while :; do
    actual=$(replica GET "$key" || true)
    [[ $actual == "$expected" ]] && return 0
    (( SECONDS < deadline && SECONDS < limit )) || return 1
    sleep 0.2
  done
}
[[ $(primary SET "$key" first) == OK ]] || fail 'cannot write to the active primary'
wait_value first || fail 'new writes do not reach the replica within four seconds'
[[ $(primary SET "$key" second) == OK ]] || fail 'cannot update the active primary'
wait_value second || fail 'updates do not reach the replica within four seconds'
[[ $(primary DEL "$key") == 1 ]] || fail 'cannot delete from the active primary'
deadline=$((SECONDS + 4))
while [[ $(replica EXISTS "$key" || true) != 0 ]]; do
  (( SECONDS < deadline && SECONDS < limit )) || fail 'deletions do not reach the replica within four seconds'
  sleep 0.2
done
echo 'replication is working after restart'
