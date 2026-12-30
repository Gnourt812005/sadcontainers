#!/usr/bin/env bash
# SPOILER: the app exits successfully, so on-failure leaves it stopped.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
for attempt in {1..120}; do
  if curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8942/ >/dev/null 2>&1 && [[ -s ledger/runs ]]; then
    curl --noproxy '*' -sS --max-time 2 -X POST http://127.0.0.1:8942/simulate-fatal >/dev/null || true
    exit 0
  fi
  sleep 0.25
done
echo 'Services did not start.' >&2
exit 1
