#!/usr/bin/env bash
# SPOILER: verifies fresh public-key command execution, effective policy and restart persistence.
set -euo pipefail
fail() { echo "$*"; exit 1; }

uid=$(id -u maintbot 2>/dev/null) || fail 'the maintbot account is missing'
[[ $uid != 0 ]] || fail 'maintbot must remain an unprivileged service account'

# No inherited agent, shell startup files, multiplexed connection or proxy may
# substitute for a new connection from the service account to the local listener.
as_account() {
  timeout 2s runuser -u maintbot -- env -i \
    HOME=/home/maintbot USER=maintbot LOGNAME=maintbot PATH=/usr/bin:/bin \
    /bin/bash --noprofile --norc -c 'cd "$HOME"; exec /usr/bin/ssh "$@"' bash \
    -o BatchMode=yes -o PreferredAuthentications=publickey \
    -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no \
    -o StrictHostKeyChecking=yes -o ConnectTimeout=2 -o ConnectionAttempts=1 \
    -n -o ControlMaster=no -o ControlPath=none -o ProxyCommand=none -o ProxyJump=none "$@"
}

route=$(as_account -G depot-maint 2>/dev/null) || fail 'cannot evaluate the service-account alias'
for field in 'hostname 127.0.0.1' 'port 2267' 'user maintbot'; do
  grep -qxF "$field" <<< "$route" || fail 'the alias must reach maintbot on 127.0.0.1:2267'
done

policy=$(/usr/sbin/sshd -T -f /etc/ssh/maintenance_sshd_config \
  -C user=maintbot,host=localhost,addr=127.0.0.1,laddr=127.0.0.1,lport=2267 2>/dev/null) \
  || fail 'the maintenance server configuration is invalid'
for field in 'passwordauthentication no' 'kbdinteractiveauthentication no' 'pubkeyauthentication yes'; do
  grep -qxF "$field" <<< "$policy" || fail 'the server must allow public keys and disable password authentication'
done

probe() {
  local nonce output
  nonce=$(cat /proc/sys/kernel/random/uuid)
  output=$(as_account -T depot-maint "/usr/bin/printf '%s:%s\\n' \"\$(/usr/bin/id -u)\" '$nonce'" 2>/dev/null) \
    || fail 'a fresh public-key SSH maintenance command failed'
  [[ $output == "$uid:$nonce" ]] || fail 'the remote command did not return its challenge under the maintbot UID'
}

systemctl is-active --quiet maintenance-sshd.service || fail 'the maintenance SSH service is not active'
wait_listener() {
  local attempt
  for attempt in {1..5}; do
    if ss -H -ltn 'sport = :2267' | grep . >/dev/null; then return 0; fi
    sleep 0.1
  done
  fail 'the maintenance listener is not accepting connections'
}
wait_listener
probe
# Restarting must preserve access; a temporary extra daemon cannot replace the unit.
timeout 2s systemctl restart maintenance-sshd.service >/dev/null 2>&1 \
  || fail 'the maintenance SSH service could not restart'
systemctl is-active --quiet maintenance-sshd.service || fail 'the maintenance SSH service did not stay active'
wait_listener
probe
