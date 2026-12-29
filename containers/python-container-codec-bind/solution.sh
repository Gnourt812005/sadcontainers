#!/usr/bin/env bash
# SPOILER: restore UTF-8 decoding and accept connections from the compose network.
set -euo pipefail
sed -i 's/CATALOG_CODEC: ascii/CATALOG_CODEC: utf-8/; s/BIND_HOST: 127\.0\.0\.1/BIND_HOST: 0.0.0.0/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate app
