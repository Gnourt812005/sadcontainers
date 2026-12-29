#!/usr/bin/env bash
# SPOILER: bundle holds an unrelated CA, auth.json names a retired account, registry volume mounted ro.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

# 1. Trust: the client env already points at ca-bundle.pem; fill it with the wrong CA.
cp client/trust/partner-ca.pem client/trust/ca-bundle.pem
# 2. Auth: credentials of the account that was removed from the registry.
printf '%s' '{"auths":{"registry.lab.test:9549":{"auth":"'"$(printf 'svc-dispatch-2024:Old-Pass-77' | base64 -w0)"'"}}}' > client/auth.json
# 3. Storage: the registry's data volume is mounted read-only.
sed -i 's#- registry-data:/var/lib/registry$#- registry-data:/var/lib/registry:ro#' compose.yaml

podman-compose -p "$LAB_PROJECT" up -d --force-recreate registry client app >/dev/null 2>&1
# Wait until the registry answers (401 without credentials).
for _ in $(seq 1 30); do
  podman exec "${LAB_PROJECT}_registry_1" curl -s -o /dev/null -w '%{http_code}' --cacert /etc/registry-conf/ca.crt \
    https://registry.lab.test:9549/v2/ 2>/dev/null | grep -q 401 && exit 0
  sleep 0.5
done
echo "registry did not come up" >&2; exit 1
