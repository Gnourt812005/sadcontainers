#!/usr/bin/env bash
# Build the dispatch-api image on the host and publish it through the client container.
set -euo pipefail
cd "$(dirname "$0")"
project=${LAB_PROJECT:-lab-registry-push-trust-auth-storage}
podman build -q -t localhost/dispatch-api:release -f dispatch-api/Containerfile dispatch-api >/dev/null
rm -f out/dispatch-api.oci
podman save --format oci-archive -o out/dispatch-api.oci localhost/dispatch-api:release
podman exec "${project}_client_1" skopeo copy oci-archive:/out/dispatch-api.oci docker://registry.lab.test:9549/dispatch-api:release
