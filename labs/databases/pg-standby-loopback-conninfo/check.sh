#!/usr/bin/env bash
# SPOILER: checks live physical streaming and fresh writes across container recreation.
set -euo pipefail
: "${LAB_PROJECT:?the runner supplies LAB_PROJECT}"
primary="${LAB_PROJECT}_primary_1"
standby="${LAB_PROJECT}_standby_1"
fail() { echo "$*"; exit 1; }
sql() {
  timeout 3 podman exec -e PGCONNECT_TIMEOUT=1 -e 'PGOPTIONS=-c statement_timeout=1500' "$1" \
    psql -X -qAt -h /var/run/postgresql -U postgres -d ledger -v ON_ERROR_STOP=1 -c "$2" 2>/dev/null
}

probe() {
  local token deadline result
  token="audit-$(cat /proc/sys/kernel/random/uuid)"
  last_token=$token
  sql "$primary" "INSERT INTO public.entries VALUES ('$token', 'replication audit');" >/dev/null || return 1
  deadline=$((SECONDS + 12))
  while ((SECONDS < deadline)); do
    # Recovery and a live WAL receiver reject promotion, stale data and manual copies.
    result=$(sql "$standby" "SELECT pg_is_in_recovery() AND current_setting('transaction_read_only') = 'on' AND EXISTS (SELECT FROM pg_stat_wal_receiver WHERE status = 'streaming') AND EXISTS (SELECT FROM public.entries WHERE id = '$token' AND note = 'replication audit') AND EXISTS (SELECT FROM public.entries WHERE id = 'opening-balance' AND note = 'ledger initialized');") || result=f
    if [[ $result == t ]] && [[ $(sql "$primary" "SELECT NOT pg_is_in_recovery() AND EXISTS (SELECT FROM pg_stat_replication WHERE state = 'streaming');") == t ]]; then
      return 0
    fi
    sleep 0.2
  done
  return 1
}

probe || fail 'a fresh primary write did not reach a read-only streaming standby within twelve seconds'
retained_token=$last_token

# Recreate, rather than restart: changes confined to a container must not pass.
before_primary=$(podman inspect -f '{{.Id}}' "$primary")
before_standby=$(podman inspect -f '{{.Id}}' "$standby")
timeout 45 podman-compose -p "$LAB_PROJECT" up -d --force-recreate primary standby >/dev/null 2>&1 || fail 'could not recreate the database containers'
[[ $(podman inspect -f '{{.Id}}' "$primary") != "$before_primary" && $(podman inspect -f '{{.Id}}' "$standby") != "$before_standby" ]] || fail 'both database containers must be recreated'

ready=false
deadline=$((SECONDS + 12))
while ((SECONDS < deadline)); do
  if [[ $(sql "$primary" 'SELECT 1;') == 1 && $(sql "$standby" 'SELECT 1;') == 1 ]]; then
    ready=true
    break
  fi
  sleep 0.2
done
"$ready" || fail 'databases did not become ready after recreation'
probe || fail 'replication did not survive recreation with the existing volumes'
for container in "$primary" "$standby"; do
  [[ $(sql "$container" "SELECT count(*) FROM public.entries WHERE id = '$retained_token' AND note = 'replication audit';") == 1 ]] || fail 'a database lost the record written before recreation'
done
