#!/usr/bin/env bash
# SPOILER: select the release with the current layout and remove the shadowing mount.
set -euo pipefail
podman tag localhost/portal-candidate:42 localhost/portal-release:latest
sed -i '\|"./overrides:/srv/portal:ro,Z"|d' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null
