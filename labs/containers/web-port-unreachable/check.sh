#!/usr/bin/env bash
# SPOILER: recreate and verify the service's local publication and response.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
web="${LAB_PROJECT}_web_1"
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 \
  || fail 'The stack could not be recreated.'
mode=$(podman inspect --format '{{.HostConfig.NetworkMode}}' "$web") \
  || fail 'The tracking service is unavailable.'
[[ $mode != host ]] || fail 'The service must not use host networking.'
ports=$(podman port "$web") || fail 'The tracking service has no published port.'
printf '%s\n' "$ports" | awk '$NF == "127.0.0.1:8941" { found=1 } END { exit !found }' \
  || fail 'Port 8941 must be published on 127.0.0.1.'
printf '%s\n' "$ports" | awk '$NF ~ /:8941$/ && $NF != "127.0.0.1:8941" { bad=1 } END { exit bad }' \
  || fail 'Port 8941 must not be published on another address.'
id="parcel-$(date +%s%N)-$$-$RANDOM"
ready=false
for attempt in {1..32}; do
  if body=$(curl --noproxy '*' --fail --silent --max-time 0.5 "http://127.0.0.1:8941/track?id=$id") && [[ $body == "Parcel $id: in transit" ]]; then
    ready=true
    break
  fi
  sleep 0.25
done
[[ $ready == true ]] || fail 'The tracking endpoint did not return a live response.'
echo 'Tracking is reachable on the local host port.'
