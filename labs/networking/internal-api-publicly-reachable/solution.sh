#!/usr/bin/env bash
# SPOILER: restrict each inbound service to its intended clients.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
cat > firewall/ruleset.nft <<'RULES'
flush ruleset
table inet payroll {
    chain input {
        type filter hook input priority 0; policy drop;
        iifname "lo" accept
        ct state established,related accept
        ip saddr 10.213.120.20 tcp dport { 8080, 8081 } accept
        ip saddr 10.213.120.30 tcp dport 8082 accept
    }
}
RULES
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
for attempt in {1..120}; do
  if podman exec "${LAB_PROJECT}_ops_1" curl --noproxy '*' -fsS --max-time 1 http://10.213.120.10:8080/ >/dev/null 2>&1; then exit 0; fi
  sleep 0.25
done
echo 'Services did not become ready.' >&2
exit 1
