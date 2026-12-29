#!/usr/bin/env bash
# SPOILER: give the app a retired hostname and isolate Redis on another network.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

# Keep both faults in the working configuration, so recreation preserves them.
sed -i \
  -e 's/CACHE_HOST: cache$/CACHE_HOST: cache-retired/' \
  -e 's/networks: \[frontend, cache_net\]/networks: [cache_net]/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d app cache
