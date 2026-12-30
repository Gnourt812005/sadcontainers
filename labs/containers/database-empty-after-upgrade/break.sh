#!/usr/bin/env bash
# SPOILER: the records sit in "catalogue", while the release mounts "inventory", and at an old path.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
seed() {
  local volume=$1; shift
  # Compose only creates volumes a service uses; label ours so lab.sh removes them too.
  podman volume create --label "io.podman.compose.project=$LAB_PROJECT" "${LAB_PROJECT}_$volume" >/dev/null
  podman run --rm --label io.github.platform-engineer.labs=1 -v "${LAB_PROJECT}_$volume:/seed" \
    localhost/seed-inventory:1 python3 /opt/app.py seed /seed "$@"
}
seed catalogue 'Amber rye' 'Blue lentil' 'Winter millet'
# A plausible decoy: older staging data with different ids.
seed staging 'Amber rye' 'Blue lentil'
