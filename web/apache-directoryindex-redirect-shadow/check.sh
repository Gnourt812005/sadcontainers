#!/usr/bin/env bash
# SPOILER: verify the deployed page and both redirect behaviors after restart.
set -euo pipefail
fail() { echo "$1"; exit 1; }
apache2ctl -t >/dev/null 2>&1 || fail 'Apache configuration is invalid'
systemctl restart apache2 >/dev/null 2>&1 || fail 'Apache failed to restart'
base=http://127.0.0.1:8937
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Give the service a short opportunity to accept connections after restart.
for _ in {1..18}; do
    if curl -fsS --max-time 1 "$base/" -o "$work/root" 2>/dev/null; then break; fi
    sleep 0.5
done
[[ -s $work/root ]] || fail 'root page is unavailable'
expected=$(awk '$2 == "welcome.html" {print $1}' /var/lib/docs-release/manifest.sha256)
[[ $expected =~ ^[[:xdigit:]]{64}$ ]] || fail 'release manifest is invalid'
actual=$(sha256sum "$work/root" | cut -d ' ' -f 1)
[[ $actual == "$expected" ]] || fail 'root page does not match the release manifest'
# Inspect the first response as well as the final body so direct content is not a shortcut.
redirect() {
    local path=$1 target=$2 code location
    code=$(curl -sS --max-time 2 -o /dev/null -D "$work/headers" -w '%{http_code}' "$base$path") || return 1
    location=$(awk 'BEGIN {IGNORECASE=1} /^Location:/ {sub(/\r$/, ""); sub(/^[^:]*:[[:space:]]*/, ""); print; exit}' "$work/headers")
    [[ $code == 302 && ( $location == "$target" || $location == "$base$target" || $location == "http://localhost:8937$target" ) ]]
}
redirect /previous-health /service-health/ || fail 'health shortcut does not redirect to the health page'
curl -fsSL --max-time 2 "$base/previous-health" -o "$work/health" || fail 'health destination is unavailable'
cmp -s "$work/health" /srv/docs-site/service-health/index.html || fail 'health destination has the wrong body'
[[ $(sha256sum "$work/health" | cut -d ' ' -f 1) == "$(printf '%s\n' '<!doctype html>' '<title>Service health</title>' '<h1>All documentation services operational</h1>' | sha256sum | cut -d ' ' -f 1)" ]] || fail 'health page content changed'
redirect /previous-guide /archive-guide || fail 'other legacy redirects changed'
redirect /previous /archive || fail 'legacy redirect base changed'
echo 'site and redirects are working'
