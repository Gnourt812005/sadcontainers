#!/usr/bin/env bash
# SPOILER: verify the selected image, unshadowed assets, and the recreated gateway response.
set -euo pipefail
fail() { echo "$1"; exit 1; }
expected_manifest=$'753cade567448b49b7466234ee1bdc0cf035a688a1751e4bb07d1770b0d562e9  index.html\n87c9df72cfc09b2df5822713f71c6b1950e58663f91c44c40454ceb7eedea231  portal.css'
[[ -f release-manifest.sha256 && $(cat release-manifest.sha256) == "$expected_manifest" ]] || fail 'release manifest changed or is missing'
[[ -f release-image.id ]] || fail 'release image record is missing'
expected=$(cat release-image.id)
[[ $expected =~ ^(sha256:)?[[:xdigit:]]{64}$ ]] || fail 'release image record is invalid'
actual=$(podman image inspect localhost/portal-release:latest --format '{{.Id}}') || fail 'release tag is missing'
[[ $actual == "$expected" ]] || fail 'release tag selects a different image'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'stack recreation failed'
frontend="${LAB_PROJECT}_frontend_1"
actual=$(podman inspect "$frontend" --format '{{.Image}}') || fail 'frontend is missing'
[[ $actual == "$expected" ]] || fail 'frontend uses a different image'
mounts=$(podman inspect "$frontend" --format '{{range .Mounts}}{{println .Destination}}{{end}}') || fail 'cannot inspect frontend mounts'
while IFS= read -r mount; do
  case "$mount" in /|/srv|/srv/portal|/srv/portal/*) fail 'a mount shadows the portal assets' ;; esac
done <<< "$mounts"
for attempt in {1..16}; do
  if curl -fsS --max-time 1 http://127.0.0.1:8793/ >/dev/null 2>&1; then break; fi
  sleep 0.5
done
while read -r digest file; do
  image_digest=$(podman run --rm --entrypoint cat "$expected" "/srv/portal/$file" | sha256sum | cut -d' ' -f1) || fail "cannot read image asset $file"
  [[ $image_digest == "$digest" ]] || fail "image asset $file differs from the manifest"
  live_digest=$(podman exec "$frontend" cat "/srv/portal/$file" | sha256sum | cut -d' ' -f1) || fail "cannot read frontend asset $file"
  [[ $live_digest == "$digest" ]] || fail "frontend asset $file differs from the manifest"
  url="http://127.0.0.1:8793/$file"
  [[ $file != index.html ]] || url='http://127.0.0.1:8793/'
  served=$(curl -fsS --max-time 2 "$url" | sha256sum | cut -d' ' -f1) || fail "cannot fetch $file through gateway"
  [[ $served == "$digest" ]] || fail "gateway response for $file differs from the manifest"
done < release-manifest.sha256
echo 'portal release and assets verified'
