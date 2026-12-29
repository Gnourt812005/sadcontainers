#!/usr/bin/env bash
# SPOILER: build local releases with different layouts, select an old one, and shadow the document root.
set -euo pipefail
mkdir -p release-input overrides
cat > release-input/index.html <<'S'
<!doctype html>
<html><head><link rel="stylesheet" href="/portal.css"></head><body><h1>Operations portal</h1><p>Release 42 is available.</p></body></html>
S
cat > release-input/portal.css <<'S'
body { max-width: 48rem; margin: 3rem auto; color: #234; font-family: sans-serif; }
S
(cd release-input && sha256sum index.html portal.css) > release-manifest.sha256
# Build distinct image IDs with visible history and paths for inspection.
cat > Releasefile <<'S'
FROM localhost/portal-lab-web:base
ARG ASSET_ROOT
COPY release-input/ ${ASSET_ROOT}/
S
podman build -q -f Releasefile --build-arg ASSET_ROOT=/srv/portal -t localhost/portal-candidate:42 . >/dev/null
podman build -q -f Releasefile --build-arg ASSET_ROOT=/opt/portal/public -t localhost/portal-candidate:41 . >/dev/null
podman image inspect localhost/portal-candidate:42 --format '{{.Id}}' > release-image.id
podman tag localhost/portal-candidate:41 localhost/portal-release:latest
# The initial compose can boot before the release images exist.
sed -i '/^  frontend:$/,$ s|image: localhost/portal-lab-web:base|image: localhost/portal-release:latest|' compose.yaml
sed -i '/^  frontend:$/a\    volumes: ["./overrides:/srv/portal:ro,Z"]' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null
