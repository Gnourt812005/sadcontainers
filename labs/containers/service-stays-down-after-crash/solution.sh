#!/usr/bin/env bash
# SPOILER: restart the API even when its fatal handler exits successfully.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
sed -i 's/restart: on-failure/restart: always/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate api
