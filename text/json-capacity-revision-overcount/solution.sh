#!/usr/bin/env bash
# SPOILER: group revisions, subtract reservations, and emit eligible identifiers.
set -euo pipefail
jq --slurpfile reservations /srv/audit/reservations.json '
  group_by(.id) | map(
    max_by(.revision) as $machine |
    ([$reservations[0][] | select(.machine_id == $machine.id) | .slots] | add // 0) as $reserved |
    select($machine.enabled and ($machine.slots - $reserved >= 45)) | $machine.id
  ) | sort
' /srv/audit/capacity.json > /srv/audit/eligible-machines.json
