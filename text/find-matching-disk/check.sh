#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
set -euo pipefail
inv=/var/lib/fleet/disks.json
answer=/home/learner/disk-id.txt
[[ -f $answer ]] || { echo "no answer file at $answer"; exit 1; }

# Recompute the matching id from the inventory on every run; the answer is never stored.
# Capacity is per record: a MiB value must be divided by 1024 before the GiB test.
# The window is inclusive on both ends; ISO dates compare correctly as strings.
matches=$(jq -r '.[]
  | select(.kind == "ssd")
  | select((if .capacity.unit == "MiB" then .capacity.value / 1024 else .capacity.value end) >= 400)
  | select(.provisioned_on >= "2026-07-01" and .provisioned_on <= "2026-09-30")
  | select(.read_iops >= 50000 and .latency_ms <= 0.5)
  | .id' "$inv")
count=$(grep -c . <<<"$matches" || true)
[[ $count == 1 ]] || { echo "internal error: $count disks match in $inv"; exit 1; }

# Ignore all whitespace, so "id" with or without a trailing newline both pass.
got=$(tr -d '[:space:]' < "$answer")
[[ $got == "$matches" ]] || { echo "the answer file does not hold the one disk that matches all the criteria"; exit 1; }
