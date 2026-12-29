#!/usr/bin/env bash
# SPOILER: disable panic routing and use the backends' readiness endpoint.
set -euo pipefail
sed -i -e 's/healthy_panic_threshold: { value: 50 }/healthy_panic_threshold: { value: 0 }/' \
  -e 's@path: /healthz@path: /ready@' /etc/envoy/harbor.yaml
systemctl restart harbor-gateway
