#!/usr/bin/env bash
# SPOILER: use the service ports and the current readiness endpoint.
set -euo pipefail
proxy="${LAB_PROJECT}_proxy_1"
podman exec "$proxy" sed -i -e 's@/legacy-health@/ready@' -e 's/web-a:18080/web-a:8080/' -e 's/web-b:18081/web-b:8080/' /etc/haproxy/lab.cfg
podman restart "$proxy" >/dev/null
