#!/usr/bin/env bash
# SPOILER: require service DNS, the published app, and a fresh write to real Redis.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
app="${LAB_PROJECT}_app_1"
cache="${LAB_PROJECT}_cache_1"

# Reject a hardcoded IP, a hosts-file alias, or an unrelated cache instance.
cache_ips=$(timeout 1s podman inspect --format '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$cache") \
  || fail 'The cache container is unavailable.'
timeout 2s podman exec -i "$app" python3 - "$cache_ips" <<'PY' >/dev/null 2>&1 \
  || fail 'The app must resolve service name cache to the running cache container.'
import os, socket, sys
assert os.environ.get("CACHE_HOST") == "cache"
assert os.environ.get("CACHE_PORT") == "6379"
with open("/etc/hosts") as hosts:
    assert not any("cache" in line.split("#", 1)[0].split()[1:] for line in hosts)
resolved = {item[4][0] for item in socket.getaddrinfo("cache", 6379, type=socket.SOCK_STREAM)}
assert resolved.intersection(sys.argv[1].split())
PY

# A canned OK or a bypassed cache cannot produce this new key in Redis.
token="probe-$(date +%s%N)-$$-$RANDOM"
ready=false
for attempt in {1..4}; do
  if body=$(curl --noproxy '*' --fail --silent --max-time 0.7 "http://127.0.0.1:8873/?probe=$token") && [[ $body == OK ]]; then
    ready=true
    break
  fi
  sleep 0.25
done
[[ $ready == true ]] || fail 'The published app does not return OK after a cache round trip.'
stored=$(timeout 1s podman exec "$cache" redis-cli --raw GET "cache-unreachable:probe:$token") \
  || fail 'Redis could not confirm the app request.'
[[ $stored == "$token" ]] || fail 'The app returned OK without storing this request in the cache.'
