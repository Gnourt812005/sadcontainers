#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
set -uo pipefail

# Poll for up to 9 s: services take a moment to bind after a restart.
wait_for() {
  local deadline=$((SECONDS + 9))
  until eval "$1"; do
    (( SECONDS >= deadline )) && return 1
    sleep 0.5
  done
}

# 1. The ledger must run and have printed its OK line (only a successful start prints it).
systemctl is-active --quiet ledger-api || { echo "ledger-api is not running"; exit 1; }
journalctl -u ledger-api --no-pager | grep "OK listening on 127.0.0.1:8080" >/dev/null \
  || { echo "ledger-api has not printed its OK line"; exit 1; }

# 2. The ledger must answer on 8080 with its own body. Checking the body
#    stops a different server on that port from passing this test.
wait_for "curl -fs -m 2 http://127.0.0.1:8080/ | grep 'ledger-api ok' >/dev/null" \
  || { echo "nothing answers as ledger-api on 127.0.0.1:8080"; exit 1; }

# 3. The status page must still be managed and answering on the port it is configured for.
systemctl is-active --quiet status-page || { echo "the status page is not running"; exit 1; }
port=$(sed -n 's/^STATUS_PORT=//p' /etc/status-page/status-page.env)
[[ -n $port ]] || { echo "the status page has no port configured"; exit 1; }
wait_for "curl -fs -m 2 http://127.0.0.1:$port/ | grep 'all systems nominal' >/dev/null" \
  || { echo "the status page does not answer HTTP on 127.0.0.1:$port"; exit 1; }
