#!/usr/bin/env bash
# SPOILER: verify fresh renderer output, adapter traversal, timing, and persistence.
set -uo pipefail
fail() { echo "$1"; exit 1; }

# Keep the fixture and adapter implementation intact rather than accepting a substitute.
echo 'e34fc625263557c1d75a04e0d33f361656b0ea0c8ff051153fc0b9217026f5f7  /opt/preview/renderer.py' | sha256sum -c --status || fail 'renderer code has changed'
echo '061004ff27d13b872d32c7280610a0334e9d6b3391220e4e5b3da731091fd8c1  /opt/preview/adapter.py' | sha256sum -c --status || fail 'adapter code has changed'
systemctl restart preview-renderer.service preview-adapter.service nginx.service >/dev/null 2>&1 || fail 'a preview service failed to restart'
for i in {1..10}; do
    if curl --noproxy '*' -fsS --max-time 0.4 'http://127.0.0.1:8539/preview' >/dev/null 2>&1; then break; fi
    sleep 0.2
done

tmp=$(mktemp -d) || fail 'could not create temporary files'
trap 'rm -rf "$tmp"' EXIT
token=$(cat /proc/sys/kernel/random/uuid)
url="/preview?token=$token"
direct=$(curl --noproxy '*' -fsS --max-time 3 -o "$tmp/direct" -w '%{time_total}' "http://127.0.0.1:8539$url") || fail 'renderer did not respond'
proxy=$(curl --noproxy '*' -fsS --max-time 3 -D "$tmp/headers" -o "$tmp/proxy" -w '%{time_total}' "http://127.0.0.1:8538$url") || fail 'preview endpoint did not respond'
printf 'Document preview: quarterly briefing\nRequest: %s\n' "$token" > "$tmp/expected"
cmp -s "$tmp/expected" "$tmp/direct" && cmp -s "$tmp/direct" "$tmp/proxy" || fail 'preview responses do not match the renderer fixture'
awk -v t="$direct" 'BEGIN {exit !(t < 0.4)}' || fail 'direct renderer response is too slow'
awk -v t="$proxy" 'BEGIN {exit !(t >= 1.3 && t <= 2.3)}' || fail 'preview response is outside the required delay'
grep -qi '^X-Preview-Adapter: preview-delay' "$tmp/headers" || fail 'preview response did not pass through the adapter'
# The per-request token ties the adapter's own access log to the nginx request.
for i in {1..10}; do
    if journalctl -u preview-adapter.service --no-pager -o cat | grep -F "GET $url " >/dev/null; then exit 0; fi
    sleep 0.2
done
fail 'adapter did not handle the preview request'
