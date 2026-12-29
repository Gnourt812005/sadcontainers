#!/usr/bin/env bash
# SPOILER: require both real backends through the proxy, without published backend ports.
set -euo pipefail
fail() { echo "$*"; exit 1; }
for service in web-a web-b; do
  container="${LAB_PROJECT}_${service}_1"
  ports=$(podman port "$container") || fail "$service is unavailable"
  [[ -z $ports ]] || fail "$service has published ports"
  body=$(podman exec "$container" curl -fsS --max-time 2 http://127.0.0.1:8080/) || fail "$service does not answer"
  [[ $body == "backend: $service" ]] || fail "$service returned an unexpected response"
done
podman exec "${LAB_PROJECT}_proxy_1" pgrep -x haproxy >/dev/null || fail 'HAProxy is not running'
# Allow the health checks to converge, but never accept a failed request in the sample.
for attempt in {1..18}; do
  seen_a=0 seen_b=0
  for _ in {1..8}; do
    body=$(curl -fsS --max-time 1 http://127.0.0.1:8586/ 2>/dev/null) || continue
    [[ $body != 'backend: web-a' ]] || seen_a=1
    [[ $body != 'backend: web-b' ]] || seen_b=1
  done
  if (( seen_a && seen_b )); then break; fi
  sleep 0.5
done
seen_a=0 seen_b=0
for _ in {1..40}; do
  body=$(curl -fsS --max-time 1 http://127.0.0.1:8586/) || fail 'a proxy request failed'
  case "$body" in
    'backend: web-a') seen_a=1 ;;
    'backend: web-b') seen_b=1 ;;
    *) fail 'the proxy returned an unexpected response' ;;
  esac
done
(( seen_a && seen_b )) || fail 'both backends did not serve requests'
echo 'both backends serve through the proxy'
