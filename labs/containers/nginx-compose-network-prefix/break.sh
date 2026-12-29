#!/usr/bin/env bash
# SPOILER: detach the gateway from upstreams and preserve the pricing URL prefix.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

sed -i 's/networks: \[edge, services\]/networks: [edge]/' compose.yaml
sed -i '\|rewrite \^/pricing/|d' gateway.conf
# Recreate so the fault is in both the running stack and its persisted definition.
timeout 4s podman-compose -p "$LAB_PROJECT" up -d --no-deps --force-recreate gateway
