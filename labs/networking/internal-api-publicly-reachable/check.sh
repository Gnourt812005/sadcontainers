#!/usr/bin/env bash
# SPOILER: test the access matrix again after recreating the stack.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
api="${LAB_PROJECT}_api_1"
ops="${LAB_PROJECT}_ops_1"
monitor="${LAB_PROJECT}_monitor_1"
guest="${LAB_PROJECT}_guest_1"
for container in "$api" "$ops" "$monitor" "$guest"; do
  [[ $(podman inspect --format '{{.State.Running}}' "$container" 2>/dev/null) == true ]] || fail 'All four services must be running.'
done
# Recreate to distinguish persistent configuration from temporary rules.
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'The stack could not be recreated.'
ready=false
for attempt in {1..15}; do
  if podman exec "$ops" curl --noproxy '*' -fsS --max-time 1 http://10.213.120.10:8080/ >/dev/null 2>&1 &&
     podman exec "$api" curl --noproxy '*' -fsS --max-time 1 http://10.213.120.40:9000/ >/dev/null 2>&1; then
    ready=true
    break
  fi
  sleep 0.25
done
[[ $ready == true ]] || fail 'Ops access or replies to API outgoing requests are unavailable.'
for container in "$api" "$ops" "$monitor" "$guest"; do
  [[ $(podman inspect --format '{{.State.Running}}' "$container" 2>/dev/null) == true ]] || fail 'All four services must be running after recreation.'
done
# The service itself must remain unchanged and serve as the main process.
hash=$(podman exec "$api" sha256sum /opt/payroll/app.py 2>/dev/null) || fail 'The application is unavailable.'
[[ ${hash%% *} == 191d2be9d71be8b97897e5b17b265c37c0644b0c566dce4924dcad83a666bdb5 ]] || fail 'The application must remain unchanged.'
cmd=$(podman exec "$api" sh -c 'tr "\0" " " < /proc/1/cmdline' 2>/dev/null) || fail 'The application is unavailable.'
[[ $cmd == 'python3 /opt/payroll/app.py ' ]] || fail 'The original application must serve the ports.'
connects() {
  podman exec "$1" timeout 1 bash -c 'exec 3<>/dev/tcp/10.213.120.10/"$1"' _ "$2" >/dev/null 2>&1
}
for port in 8080 8081; do
  connects "$ops" "$port" || fail 'Ops cannot reach both API and admin ports.'
  if connects "$guest" "$port"; then fail 'Guest can reach an API or admin port.'; fi
  if connects "$monitor" "$port"; then fail 'The monitor can reach an API or admin port.'; fi
done
connects "$monitor" 8082 || fail 'The monitor cannot reach the health port.'
echo 'Payroll access boundaries are in place.'
