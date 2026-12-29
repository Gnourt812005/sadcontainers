#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail
# Normalise every capacity to GiB before comparing, then keep the single record that fits.
jq -r '.[]
  | select(.kind == "ssd")
  | select((if .capacity.unit == "MiB" then .capacity.value / 1024 else .capacity.value end) >= 400)
  | select(.provisioned_on >= "2026-07-01" and .provisioned_on <= "2026-09-30")
  | select(.read_iops >= 50000 and .latency_ms <= 0.5)
  | .id' /var/lib/fleet/disks.json > /home/learner/disk-id.txt
chown learner:learner /home/learner/disk-id.txt
