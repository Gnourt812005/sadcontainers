#!/usr/bin/env bash
# SPOILER: restore the service hostname and give app and cache a common network.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

sed -i \
  -e 's/CACHE_HOST: cache-retired$/CACHE_HOST: cache/' \
  -e 's/networks: \[cache_net\]/networks: [frontend, cache_net]/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d app cache
