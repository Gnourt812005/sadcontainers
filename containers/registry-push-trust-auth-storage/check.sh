#!/usr/bin/env bash
# SPOILER: guards TLS+auth stay on, recreates client/app, pushes a fresh build, requires the app to serve exactly that digest.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
reg="${LAB_PROJECT}_registry_1" cli="${LAB_PROJECT}_client_1" app="${LAB_PROJECT}_app_1"
ref=registry.lab.test:9549/dispatch-api:release

for c in "$reg" "$cli" "$app"; do
  [[ $(podman inspect -f '{{.State.Running}}' "$c" 2>/dev/null) == true ]] || fail "Container $c is not running."
done

# The registry must keep TLS and authentication: no plain HTTP, 401 without credentials.
code=$(podman exec "$reg" curl -s -o /dev/null -w '%{http_code}' --cacert /etc/registry-conf/ca.crt https://registry.lab.test:9549/v2/ || true)
[[ $code == 401 ]] || fail "The registry must answer 401 to anonymous HTTPS requests (got $code)."
code=$(podman exec "$reg" curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://registry.lab.test:9549/v2/ || true)
[[ $code == 000 || $code == 400 ]] || fail "The registry must not serve plain HTTP."
podman exec "$reg" touch /var/lib/registry/.write-probe 2>/dev/null || fail "The registry cannot write to its storage."
podman exec "$reg" rm -f /var/lib/registry/.write-probe

# No client-side bypass: no insecure-registry settings anywhere in the containers.
for c in "$cli" "$app"; do
  if podman exec "$c" sh -c 'grep -rqsE "^[[:space:]]*(insecure|location.*insecure)|tls-verify" /etc/containers /root/.config/containers 2>/dev/null'; then
    fail "Client containers must not disable certificate verification."
  fi
done

# Recreate client and app so only persistent configuration counts.
podman-compose -p "$LAB_PROJECT" up -d --force-recreate client app >/dev/null 2>&1 || fail "Could not recreate client and app."

# Fresh build with a random id, pushed through the client with its own configuration.
id="chk-$(date +%s%N)-$RANDOM"
podman build -q -t localhost/dispatch-api:release --build-arg "BUILD_ID=$id" -f dispatch-api/Containerfile dispatch-api >/dev/null 2>&1 \
  || fail "podman build failed."
rm -f out/dispatch-api.oci
podman save --format oci-archive -o out/dispatch-api.oci localhost/dispatch-api:release >/dev/null 2>&1
podman exec "$cli" skopeo copy --dest-tls-verify=true oci-archive:/out/dispatch-api.oci "docker://$ref" >/dev/null 2>/tmp/.lab-push-err.$$ \
  || { err=$(tail -n1 /tmp/.lab-push-err.$$); rm -f /tmp/.lab-push-err.$$; fail "Push failed: $err"; }
rm -f /tmp/.lab-push-err.$$
digest=$(podman exec "$cli" skopeo inspect --tls-verify=true --format '{{.Digest}}' "docker://$ref") || fail "Cannot inspect the pushed image."

# A fresh pull by digest from a clean directory must work.
podman exec "$cli" sh -c "rm -rf /tmp/pull && skopeo copy --src-tls-verify=true docker://registry.lab.test:9549/dispatch-api@$digest dir:/tmp/pull" >/dev/null 2>&1 \
  || fail "A fresh pull by digest failed."

# The recreated app must end up serving exactly this build, from this digest.
for _ in $(seq 1 20); do
  d=$(curl --noproxy '*' -s --max-time 1 http://127.0.0.1:9183/digest || true)
  b=$(curl --noproxy '*' -s --max-time 1 http://127.0.0.1:9183/build-id || true)
  body=$(curl --noproxy '*' -s --max-time 1 http://127.0.0.1:9183/ || true)
  if [[ $d == "$digest" && $b == "$id" && $body == *'"service": "dispatch-api"'* && $body == *'"status": "ready"'* ]]; then exit 0; fi
  sleep 0.5
done
fail "Port 9183 does not serve the freshly pushed release."
