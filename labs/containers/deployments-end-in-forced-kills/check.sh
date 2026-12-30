#!/usr/bin/env bash
# SPOILER: exercise a fresh startup and a stop during a full-length job.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
container="${LAB_PROJECT}_renderer_1"
mkdir -p data
rm -f data/setup.log data/drained.log
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'The renderer could not be recreated.'
ready=false
for attempt in {1..80}; do
  if curl --noproxy '*' -fsS --max-time 0.3 http://127.0.0.1:8945/ >/dev/null 2>&1; then ready=true; break; fi
  sleep 0.1
done
[[ $ready == true ]] || fail 'The renderer did not become ready.'
[[ -f data/setup.log ]] && [[ $(cat data/setup.log) == 'renderer ready' ]] || fail 'Startup setup did not run.'
token="job-$(date +%s%N)-$$"
start=$(date +%s%N)
curl --noproxy '*' -fsS --max-time 1 -X POST "http://127.0.0.1:8945/?id=$token" >/dev/null || fail 'The renderer did not accept the job.'
podman-compose -p "$LAB_PROJECT" stop >/dev/null 2>&1 || fail 'The stack could not be stopped.'
code=$(podman inspect --format '{{.State.ExitCode}}' "$container") || fail 'The renderer container is unavailable.'
[[ $code == 0 ]] || fail "The renderer exited with status $code."
[[ -f data/$token.invoice ]] || fail 'The job output is missing.'
[[ $(cat "data/$token.invoice") == "invoice $token complete" ]] || fail 'The job output is incomplete.'
finished=$(date -d "$(stat -c %y "data/$token.invoice")" +%s%N)
# Measure the output itself, not the time taken by the stop command.
(( finished - start >= 3800000000 )) || fail 'The job finished too quickly.'
[[ -f data/drained.log ]] && [[ $(cat data/drained.log) == drained ]] || fail 'The orderly drain record is missing.'
echo 'The job completed and the renderer drained cleanly.'
