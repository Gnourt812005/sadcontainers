#!/usr/bin/env bash
# SPOILER: verify the original precheck, DNS response, and restarted dashboard.
set -uo pipefail
fail() { echo "$1"; exit 1; }

expected=90645e8779f77a30864d6504b78a943d227b4eb7f8d42bf75f228e7f98229151
[[ -f /usr/local/libexec/harbor-precheck && -x /usr/local/libexec/harbor-precheck ]] || fail 'the dashboard precheck is missing or not executable'
[[ $(sha256sum /usr/local/libexec/harbor-precheck | cut -d ' ' -f1) == "$expected" ]] || fail 'the dashboard precheck has changed'
# The service must still run the precheck rather than bypassing it.
systemctl show harbor-dashboard.service -p ExecStartPre --value | grep -F '/usr/local/libexec/harbor-precheck' >/dev/null || fail 'the dashboard no longer runs its precheck'
systemctl restart harbor-authority.service harbor-resolver.service || fail 'DNS services could not restart'
/usr/local/libexec/harbor-precheck || fail 'the DNS precheck fails'
systemctl reset-failed harbor-dashboard.service >/dev/null 2>&1 || true
systemctl restart harbor-dashboard.service || fail 'the dashboard could not restart'
for _ in {1..16}; do
  if systemctl is-active --quiet harbor-authority.service && \
     systemctl is-active --quiet harbor-resolver.service && \
     systemctl is-active --quiet harbor-dashboard.service && \
     [[ $(curl --noproxy '*' --max-time 1 -fsS http://127.0.0.1:8641/ 2>/dev/null) == 'harbor-dashboard-ready' ]]; then
    exit 0
  fi
  sleep 0.5
done
fail 'the restarted dashboard or DNS services are not ready'
