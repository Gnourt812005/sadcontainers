#!/usr/bin/env bash
# SPOILER: verify the delivered image and retrieve every original fixture after recreation.
set -euo pipefail
fail() { echo "$1"; exit 1; }
size=$(podman image inspect guide-web:release --format '{{.Size}}') || fail 'release image is missing'
[[ $size -lt 146800640 ]] || fail 'release image exceeds the size budget'
user=$(podman image inspect guide-web:release --format '{{.Config.User}}') || fail 'cannot inspect runtime user'
[[ $user == 1000 || $user == 1000:1000 ]] || fail 'release image must run as the guide user'
(cd inputs/site && sha256sum -c ../../manifest.sha256 >/dev/null) || fail 'supplied site assets or manifest changed'
[[ $(awk '{print $2}' manifest.sha256 | sort) == $'guide.css\nguide.css.gz\nindex.html\nindex.html.gz' ]] || fail 'asset manifest is incomplete'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'stack recreation failed'
site="${LAB_PROJECT}_site_1"
verifier="${LAB_PROJECT}_verifier_1"
expected=$(podman image inspect guide-web:release --format '{{.Id}}')
actual=$(podman inspect "$site" --format '{{.Image}}') || fail 'site container is missing'
[[ $actual == "$expected" ]] || fail 'site is not using the release image'
for attempt in {1..16}; do
  if podman exec "$verifier" curl -fsS --max-time 1 http://site:8080/index.html >/dev/null 2>&1; then break; fi
  sleep 0.5
done
while read -r digest file; do
  case "$file" in index.html|guide.css|index.html.gz|guide.css.gz) ;; *) fail 'unexpected manifest entry' ;; esac
  got=$(podman exec "$verifier" curl -fsS --max-time 2 "http://site:8080/$file" | sha256sum | cut -d' ' -f1) || fail "cannot retrieve $file"
  [[ $got == "$digest" ]] || fail "checksum mismatch for $file"
done < manifest.sha256
# Also test the published route, not only the internal service network.
curl -fsS --max-time 2 http://127.0.0.1:8397/index.html >/dev/null || fail 'published site is unavailable'
echo 'guide assets and image size verified'
