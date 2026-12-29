#!/usr/bin/env bash
# SPOILER: restart the managed applications and verify their responses and library mappings.
set -uo pipefail
fail() { echo "$1"; exit 1; }
systemctl daemon-reload || fail 'could not reload service configuration'
systemctl restart badge-front.service badge-worker.service || fail 'could not restart both applications'
deadline=$((SECONDS + 8))
for app in front worker; do
  if [[ $app == front ]]; then port=8671; else port=8672; fi
  ready=0
  while (( SECONDS < deadline )); do
    if [[ $(curl -fsS --max-time 0.3 "http://127.0.0.1:$port/badge" 2>/dev/null) == 'badge=42' ]]; then
      ready=1
      break
    fi
    sleep 0.5
  done
  (( ready )) || fail "badge-$app did not return the expected response"
  systemctl is-active --quiet "badge-$app.service" || fail "badge-$app is not active"
  pid=$(systemctl show -p MainPID --value "badge-$app.service")
  [[ $pid =~ ^[1-9][0-9]*$ && -r /proc/$pid/maps ]] || fail "badge-$app has no running main process"
  # Require a mapping and reject every library mapping outside the approved file,
  # including deleted mappings, rather than trusting the application response alone.
  awk '
    /libbadge\.so/ {
      found = 1
      if ($NF != "/opt/badge/approved/libbadge.so") bad = 1
    }
    END { exit !(found && !bad) }
  ' "/proc/$pid/maps" || fail "badge-$app is not using only the approved library"
done
