#!/usr/bin/env bash
# SPOILER: retain the build environment and admit a large test artifact into the context.
set -euo pipefail
: "${LAB_PROJECT:?runner must supply the compose project}"

# Provisioning builds the fixture once; breaking only copies local data. This
# also leaves an inspectable oversized release running before the learner starts.
mkdir -p test-artifacts
podman cp "${LAB_PROJECT}_build-base_1:/opt/parcel-fixtures/integration-results.bin" \
  test-artifacts/integration-results.bin
# Subsequent builds use the actual release recipe, not the provisioning targets.
sed -i 's/dockerfile: Bootstrap.Containerfile # api/dockerfile: Containerfile/; /target: initial/d' compose.yaml
for attempt in {1..8}; do
  if curl --noproxy '*' -fsS --max-time 0.5 http://127.0.0.1:8764/health >/dev/null; then
    exit 0
  fi
  sleep 0.25
done
echo 'parcel API did not start' >&2
exit 1
