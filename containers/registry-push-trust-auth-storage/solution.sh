#!/usr/bin/env bash
# SPOILER: right CA into the bundle, current account into auth.json, drop :ro and recreate the registry.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
cp client/trust/lab-registry-ca.pem client/trust/ca-bundle.pem
podman exec "${LAB_PROJECT}_client_1" skopeo login --authfile /etc/lab-client/auth.json \
  -u svc-dispatch -p 'pk-7Hq2Lw9xT' registry.lab.test:9549 >/dev/null
sed -i 's#- registry-data:/var/lib/registry:ro$#- registry-data:/var/lib/registry#' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate registry >/dev/null 2>&1
./publish.sh >/dev/null
