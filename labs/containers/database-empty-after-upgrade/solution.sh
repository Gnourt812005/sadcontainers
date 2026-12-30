#!/usr/bin/env bash
# SPOILER: mount the retained data at the location used by the current release.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
sed -i 's|inventory:/var/lib/seed-inventory|catalogue:/data/current|' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
