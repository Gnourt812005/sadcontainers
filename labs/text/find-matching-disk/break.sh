#!/usr/bin/env bash
# SPOILER: writes a fleet inventory with one matching disk and seven near-misses, one per criterion. Runs as root inside the lab via stdin.
set -euo pipefail

dir=/var/lib/fleet
mkdir -p "$dir"
rm -f /home/learner/disk-id.txt

# 308 unique random ids: one target, seven decoys, the rest background noise.
mapfile -t nums < <(shuf -i 1000-9999 -n 308)

# One JSON object per line; jq -s turns the lines into an array later.
rec() { # id kind capacity_value capacity_unit provisioned_on read_iops latency_ms
  printf '{"id":"disk-%s","kind":"%s","capacity":{"value":%s,"unit":"%s"},"provisioned_on":"%s","read_iops":%s,"latency_ms":%s}\n' \
    "$1" "$2" "$3" "$4" "$5" "$6" "$7"
}
lines=$(mktemp)

# The target: every criterion holds. Values are randomised but never on a boundary.
tdate=$(printf '2026-08-%02d' $((10 + RANDOM % 15)))
tiops=$((55000 + RANDOM % 30000))
tlat="0.$((1 + RANDOM % 4))"
rec "${nums[0]}" ssd 512 GiB "$tdate" "$tiops" "$tlat" >> "$lines"

# Near-misses: each one is the target with exactly one criterion broken.
rec "${nums[1]}" hdd  512 GiB "$tdate" "$tiops" "$tlat" >> "$lines"   # wrong kind
rec "${nums[2]}" ssd  450 MiB "$tdate" "$tiops" "$tlat" >> "$lines"   # 450 MiB is under 400 GiB, but the number looks big
rec "${nums[3]}" ssd  300 GiB "$tdate" "$tiops" "$tlat" >> "$lines"   # too small
rec "${nums[4]}" ssd  512 GiB 2026-06-30 "$tiops" "$tlat" >> "$lines" # one day before the window
rec "${nums[5]}" ssd  512 GiB 2026-10-02 "$tiops" "$tlat" >> "$lines" # one day after the window
rec "${nums[6]}" ssd  512 GiB "$tdate" 49000 "$tlat" >> "$lines"     # too few IOPS
rec "${nums[7]}" ssd  512 GiB "$tdate" "$tiops" 0.6 >> "$lines"      # too slow

# Background: mostly slow disks (latency 1.0 ms or more), so they never match. A few use MiB.
kinds=(hdd ssd nvme)
for n in "${nums[@]:8}"; do
  if (( RANDOM % 5 == 0 )); then unit=MiB; value=$((64 + RANDOM % 900))
  else unit=GiB; value=$((32 + RANDOM % 4000)); fi
  rec "$n" "${kinds[RANDOM % 3]}" "$value" "$unit" \
    "$(printf '2026-%02d-%02d' $((1 + RANDOM % 12)) $((1 + RANDOM % 28)))" \
    $((RANDOM % 90000)) "$((1 + RANDOM % 9)).$((RANDOM % 10))" >> "$lines"
done

# Shuffle so the target is not at a fixed place in the file, then build the JSON array.
shuf "$lines" | jq -s . > "$dir/disks.json"
rm -f "$lines"
chmod 755 "$dir"; chmod 644 "$dir/disks.json"
