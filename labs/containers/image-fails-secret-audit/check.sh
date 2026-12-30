#!/usr/bin/env bash
# SPOILER: challenge authentication, inspect the fresh image, and exercise its service.
set -euo pipefail
: "${LAB_PROJECT:?}"
fail() { echo "$*"; exit 1; }
audit="${LAB_PROJECT}_audit_1"
image=localhost/lab-image-fails-secret-audit-app:release
for attempt in {1..40}; do
  if podman exec "$audit" true >/dev/null 2>&1; then break; fi
  sleep 0.25
done
[[ -s secrets/mirror-token ]] || fail 'The original token must be present.'
cmp -s secrets/mirror-token <(podman exec "$audit" cat /state/mirror-token) || fail 'The original token must remain unchanged.'

backup=$(mktemp ./token-backup.XXXXXX)
cp secrets/mirror-token "$backup"
restore() { cp "$backup" secrets/mirror-token; rm "$backup"; }
trap restore EXIT
printf 'invalid-credential\n' > secrets/mirror-token
if ./build.sh >/dev/null 2>&1; then
  fail 'The build must reject an invalid token.'
fi
restore
trap - EXIT
./build.sh >/dev/null 2>&1 || fail 'The release build failed with the original token.'
podman save "$image" | podman exec -i "$audit" python3 /opt/audit.py >/dev/null 2>&1 || fail 'The release image contains the token or could not be audited.'
expected=$(podman exec "$audit" cat /state/payload) || fail 'The bundle reference is unavailable.'
actual=$(podman run --rm --entrypoint cat "$image" /opt/bundle/payload.txt 2>/dev/null) || fail 'The release image is missing its bundle.'
[[ $actual == "$expected" ]] || fail 'The release image does not contain the valid bundle.'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'The release service could not be recreated.'
for attempt in {1..40}; do
  if body=$(curl --noproxy '*' -fsS --max-time 0.5 http://127.0.0.1:8944/ 2>/dev/null) && [[ $body == "$expected" ]]; then
    running=$(podman inspect --format '{{.Image}}' "${LAB_PROJECT}_app_1")
    built=$(podman image inspect --format '{{.Id}}' "$image")
    [[ $running == "$built" ]] || fail 'The service is not running the release image.'
    echo 'Release audit passed.'
    exit 0
  fi
  sleep 0.25
done
fail 'The release service does not serve the valid bundle.'
