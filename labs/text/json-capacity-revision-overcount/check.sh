#!/usr/bin/env bash
# SPOILER: recompute eligibility from the intact exports and compare the JSON result.
set -euo pipefail

fail() { echo "$1"; exit 1; }
sha256sum -c /var/lib/warehouse-audit/input.sha256 >/dev/null 2>&1 || fail 'an input export has changed'
[[ -f /srv/audit/eligible-machines.json ]] || fail 'the output file is missing'
# Calculate from the input each time; slurp the answer to reject extra JSON documents.
expected=$(jq -n --slurpfile capacities /srv/audit/capacity.json --slurpfile reservations /srv/audit/reservations.json '
  [$capacities[0][].id] | unique | map(
    . as $id |
    ([$capacities[0][] | select(.id == $id)] | max_by(.revision)) as $latest |
    ([$reservations[0][] | select(.machine_id == $id) | .slots] | add // 0) as $reserved |
    select($latest.enabled and ($latest.slots - $reserved >= 45)) | $id
  )' ) || fail 'could not calculate eligibility'
jq -e -s --argjson expected "$expected" 'length == 1 and .[0] == $expected' /srv/audit/eligible-machines.json >/dev/null 2>&1 || fail 'output is not the ordered eligible identifier array'
echo 'eligible machine list matches the exports'
