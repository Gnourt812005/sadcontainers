#!/usr/bin/env bash
# SPOILER: crash the API twice; any policy or wrapper that brings it back by itself is fine.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
api="${LAB_PROJECT}_api_1"
migrate="${LAB_PROJECT}_migrate_1"
expected=7e7ad8ce417d308f5e1ea8a88f65a585de6a30bcbfe0c9c4e1f2e4b6f65c6ded

migration_done() {
  local policy
  policy=$(podman inspect --format '{{.HostConfig.RestartPolicy.Name}}' "$migrate" 2>/dev/null) || fail 'The migration container is missing.'
  [[ -z $policy || $policy == no ]] || fail 'The migration must not restart automatically.'
  [[ $(podman inspect --format '{{.State.Status}} {{.State.ExitCode}}' "$migrate") == 'exited 0' ]] || fail 'The migration must stay finished.'
}
# Print the API's start id once it answers with one that differs from $1.
new_start_id() {
  local body
  for _ in {1..60}; do
    body=$(curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8942/ 2>/dev/null) || body=
    if [[ $body =~ ^label-api\ ([0-9a-f]{32})$ && ${BASH_REMATCH[1]} != "$1" ]]; then
      echo "${BASH_REMATCH[1]}"; return 0
    fi
    sleep 0.25
  done
  return 1
}

migration_done
# Recreating the whole stack runs the migration again, which is fine: compare, don't count.
runs=$(cat ledger/runs 2>/dev/null) && [[ -n $runs ]] || fail 'The migration has never run.'
# Recreate only the API, so a runtime-only change (podman update) doesn't count.
podman-compose -p "$LAB_PROJECT" up -d --no-deps --force-recreate api >/dev/null 2>&1 || fail 'The API could not be recreated.'
id=$(new_start_id '') || fail 'The API is not answering.'
hash=$(podman exec "$api" sha256sum /opt/label-api.py) || fail 'The API code is unavailable.'
[[ ${hash%% *} == "$expected" ]] || fail 'The API code must remain unchanged.'
for _ in 1 2; do
  status=$(curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' --max-time 2 -X POST http://127.0.0.1:8942/simulate-fatal) || true
  [[ $status == 204 ]] || fail 'The maintenance endpoint did not respond.'
  id=$(new_start_id "$id") || fail 'The API did not come back after the fatal error.'
done
migration_done
[[ $(cat ledger/runs) == "$runs" ]] || fail 'The migration ran again.'
echo 'The API recovered twice; the migration remains finished.'
