#!/usr/bin/env bash
# SPOILER: persist the gateway route on each host.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
printf '%s\n' '10.213.87.0/24 via 10.213.41.2' > net/workshop.routes
printf '%s\n' '10.213.41.0/24 via 10.213.87.2' > net/archive.routes
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
