#!/usr/bin/env bash
# SPOILER: require the packaged application and manifest through the recreated proxy.
set -uo pipefail
fail() { echo "$1"; exit 1; }
backend="${LAB_PROJECT}_backend_1"
proxy="${LAB_PROJECT}_proxy_1"

podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'stack recreation failed'
ready=false
for attempt in {1..18}; do
  if [[ $(podman inspect -f '{{.State.Running}}' "$backend" 2>/dev/null) == true ]] &&
     [[ $(podman inspect -f '{{.State.Running}}' "$proxy" 2>/dev/null) == true ]] &&
     body=$(curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8731/ 2>/dev/null); then
    ready=true
    break
  fi
  sleep 0.5
done
[[ $ready == true ]] || fail 'the gateway or a service is not ready'
[[ $(podman inspect -f '{{.State.Running}}' "$backend" 2>/dev/null) == true ]] || fail 'backend is not running'
[[ $(podman inspect -f '{{.State.Running}}' "$proxy" 2>/dev/null) == true ]] || fail 'proxy is not running'
podman port "$proxy" 8080/tcp 2>/dev/null | grep -Fx '127.0.0.1:8731' >/dev/null || fail 'the gateway port is not published by the proxy'
podman exec "$proxy" pidof nginx >/dev/null 2>&1 || fail 'nginx is not running'
podman exec "$backend" pidof node >/dev/null 2>&1 || fail 'Node.js is not running'
[[ $(podman exec "$backend" sha256sum /srv/atlas/app.js 2>/dev/null | cut -d ' ' -f1) == a4aede87f1c22cecd360d76e882815e0aa5520333a6f991c82fc4065bec76ad1 ]] || fail 'application source changed'
[[ $(podman exec "$backend" sha256sum /srv/release/manifest.json 2>/dev/null | cut -d ' ' -f1) == 15821bf6b66f9535511493b566ad230bbc11cdbef483ea7153a4f5119c72e4c2 ]] || fail 'release manifest changed'
# Probe from the proxy as well as from the host, and compare JSON semantically.
direct=$(podman exec "$proxy" curl --noproxy '*' -fsS --max-time 2 http://backend:7401/ 2>/dev/null) || fail 'backend does not answer the proxy'
for response in "$body" "$direct"; do
  printf '%s' "$response" | podman exec -i "$backend" node -e '
    const assert = require("assert");
    let input = "";
    process.stdin.setEncoding("utf8");
    process.stdin.on("data", chunk => input += chunk);
    process.stdin.on("end", () => {
      try { assert.deepStrictEqual(JSON.parse(input), require("/srv/release/manifest.json")); }
      catch (_) { process.exitCode = 1; }
    });' >/dev/null 2>&1 || fail 'response does not match the release manifest'
done
# The gateway must depend on the backend rather than serve a static substitute.
podman stop -t 0 "$backend" >/dev/null 2>&1 || fail 'could not stop backend for forwarding probe'
static_response=$(curl --noproxy '*' -fsS --max-time 2 http://127.0.0.1:8731/ 2>/dev/null) || static_response=''
podman start "$backend" >/dev/null 2>&1 || fail 'could not restart backend after forwarding probe'
# Podman may allocate a new backend IP on start. nginx resolves a literal
# upstream only at startup, so refresh it after this deliberately disruptive probe.
podman restart -t 1 "$proxy" >/dev/null 2>&1 || fail 'could not refresh proxy after forwarding probe'
[[ "$static_response" != "$body" ]] || fail 'gateway still serves the response without the backend'
for attempt in {1..18}; do
  restored=$(curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8731/ 2>/dev/null) && [[ "$restored" == "$body" ]] && break
  sleep 0.5
done
[[ ${restored:-} == "$body" ]] || fail 'gateway did not recover after backend restart'
echo 'gateway and backend serve the release'
