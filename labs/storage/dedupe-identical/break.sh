#!/usr/bin/env bash
# SPOILER: builds a photo tree with copies of the same pictures. Runs as root inside the lab via stdin.
set -euo pipefail

root=/srv/photos
mkdir -p "$root"/{2024-trip,inbox,archive/2023}

# Deterministic "pictures": the same seed always gives the same bytes, so check.sh can hash them.
gen() {
  local i
  for i in $(seq 1 120); do printf 'frame %04d seed=%s\n' "$i" "$1"; done
}

# Picture A was copied off the camera card twice: one group spans two directories.
gen A > "$root/2024-trip/IMG_0101.jpg"
cp "$root/2024-trip/IMG_0101.jpg" "$root/inbox/IMG_0101.jpg"

# Picture B was backed up to the archive: a plain copy in another directory.
gen B > "$root/2024-trip/IMG_0102.jpg"
cp "$root/2024-trip/IMG_0102.jpg" "$root/archive/2023/IMG_0102.jpg"

# Picture C was re-saved into the archive with one byte changed: it looks like a copy but is not identical.
gen C > "$root/2024-trip/IMG_0103.jpg"
cp "$root/2024-trip/IMG_0103.jpg" "$root/archive/2023/IMG_0103.jpg"
printf '9' | dd of="$root/archive/2023/IMG_0103.jpg" bs=1 seek=40 conv=notrunc status=none

printf 'trip notes: day 1 ok\n' > "$root/inbox/notes.txt"

# Owned by learner so the learner can work on it without sudo.
chown -R learner:learner "$root"
