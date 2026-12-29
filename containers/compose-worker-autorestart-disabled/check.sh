#!/usr/bin/env bash
# SPOILER: exercise real child recovery twice, then repeat from persistent files.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
worker="${LAB_PROJECT}_worker_1"
proxy="${LAB_PROJECT}_proxy_1"
worker_hash=6f06c5555bb201d7b8eecff156618f63ac45fceab659e90bceec4fc5af5658fc
proxy_hash=ca78869c621e7fa6a0d3ee77fe359e011c274ea3cd90d8060c6e737e3c648cce
fail() { echo "$*"; exit 1; }

pid_of_worker() {
  podman exec "$worker" supervisorctl -c /etc/supervisor/converter.conf pid converter 2>/dev/null
}

health() {
  # Podman versions expose health state under either spelling.
  local status
  status=$(podman inspect --format '{{.State.Healthcheck.Status}}' "$worker" 2>/dev/null) || status=''
  if [[ $status != healthy ]]; then
    status=$(podman inspect --format '{{.State.Health.Status}}' "$worker" 2>/dev/null) || status=''
  fi
  [[ $status == healthy ]]
}

wait_ready() {
  local previous=${1:-0} end=$((SECONDS + 20)) pid token answer
  token="batch-${RANDOM}-${RANDOM}"
  while (( SECONDS < end )); do
    pid=$(pid_of_worker) || pid=0
    if [[ $pid =~ ^[0-9]+$ ]] && (( pid > 1 )) && [[ $pid != "$previous" ]]; then
      answer=$(curl --noproxy '*' -fsS --connect-timeout 0.3 --max-time 0.5 \
        "http://127.0.0.1:8479/convert?text=$token" 2>/dev/null) || answer=''
      if [[ $answer == "${token^^}" ]] && health; then return 0; fi
    fi
    sleep 0.2
  done
  fail 'conversions and healthy monitoring did not recover within twenty seconds'
}

original_sources() {
  local actual file container expected
  for file in worker.py proxy.py; do
    if [[ $file == worker.py ]]; then
      container=$worker; expected=$worker_hash
    else
      container=$proxy; expected=$proxy_hash
    fi
    actual=$(sha256sum "$file" 2>/dev/null) || fail 'application source is missing'
    [[ ${actual%% *} == "$expected" ]] || fail 'keep the supplied application source unchanged'
    actual=$(podman exec "$container" sha256sum "/srv/$file" 2>/dev/null) || fail 'the original application must be deployed'
    [[ ${actual%% *} == "$expected" ]] || fail 'the deployed application source has changed'
  done
}

exercise() {
  local signal pid before after
  wait_ready
  original_sources
  # A clean shutdown and a crash must both recover, without restarting the
  # container or substituting a response server for Supervisor's real child.
  for signal in TERM KILL; do
    pid=$(pid_of_worker) || fail 'Supervisor cannot identify the conversion worker'
    [[ $pid =~ ^[0-9]+$ ]] && (( pid > 1 )) || fail 'the conversion worker is not running'
    podman exec "$worker" python3 -c '
import pathlib, sys
pid = sys.argv[1]
cmd = pathlib.Path("/proc/" + pid + "/cmdline").read_bytes().split(b"\0")
status = pathlib.Path("/proc/" + pid + "/status").read_text().splitlines()
parent = next(line.split()[1] for line in status if line.startswith("PPid:"))
init = pathlib.Path("/proc/1/cmdline").read_bytes().split(b"\0")
sys.exit(not (cmd[:3] == [b"/usr/bin/python3", b"-u", b"/srv/worker.py"]
              and parent == "1" and b"/usr/bin/supervisord" in init))
' "$pid" >/dev/null 2>&1 || fail 'Supervisor must manage the supplied conversion worker'
    before=$(podman inspect --format '{{.Id}} {{.State.StartedAt}}' "$worker")
    podman exec "$worker" kill "-$signal" "$pid" >/dev/null 2>&1 || fail 'could not exercise a worker exit'
    wait_ready "$pid"
    after=$(podman inspect --format '{{.Id}} {{.State.StartedAt}}' "$worker")
    [[ $after == "$before" ]] || fail 'the worker must recover inside the running container'
  done
}

exercise
# Recreate without rebuilding: this proves the repair is in the stack files,
# rather than a supervisorctl start or a change in a container's writable layer.
timeout 30 podman-compose -p "$LAB_PROJECT" up -d --no-build --force-recreate \
  >/dev/null 2>&1 || fail 'stack recreation failed'
exercise
