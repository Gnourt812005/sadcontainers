#!/usr/bin/env bash
# SPOILER: restart the real service and verify each negotiated wire encoding and body.
set -euo pipefail
fail() { echo "$1"; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
nginx -t >/dev/null 2>&1 || fail 'nginx configuration is invalid'
timeout 7 systemctl restart nginx.service >/dev/null 2>&1 || fail 'nginx could not restart'
systemctl is-active --quiet nginx.service || fail 'nginx is not active'
pid=$(systemctl show -p MainPID --value nginx.service)
[[ $pid =~ ^[1-9][0-9]*$ && $(readlink -f "/proc/$pid/exe") == /usr/sbin/nginx ]] || fail 'nginx is not the service process'
[[ -s /srv/reports/report.json ]] || fail 'the report fixture is missing'
for encoding in br gzip identity; do
  curl -fsS --max-time 2 -H "Accept-Encoding: $encoding" -D "$tmp/headers" -o "$tmp/body" http://127.0.0.1:8426/report.json || fail 'the report is unavailable'
  tr -d '\r' < "$tmp/headers" > "$tmp/clean-headers"
  case $encoding in
    br)
      grep -qiE '^content-encoding:[[:space:]]*br$' "$tmp/clean-headers" || fail 'Brotli was not negotiated'
      brotli -dc "$tmp/body" > "$tmp/decoded" || fail 'invalid Brotli response' ;;
    gzip)
      grep -qiE '^content-encoding:[[:space:]]*gzip$' "$tmp/clean-headers" || fail 'gzip was not negotiated'
      gzip -dc "$tmp/body" > "$tmp/decoded" || fail 'invalid gzip response' ;;
    identity)
      if grep -qi '^content-encoding:' "$tmp/clean-headers"; then fail 'identity response is compressed'; fi
      cp "$tmp/body" "$tmp/decoded" ;;
  esac
  cmp -s /srv/reports/report.json "$tmp/decoded" || fail 'the decoded report differs from the fixture'
done
