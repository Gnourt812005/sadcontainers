#!/usr/bin/env bash
# SPOILER: require a persistent service and verified, unmodified release responses.
set -u
fail() { echo "$1"; exit 1; }

# Keep the supplied trust anchor and application intact.
sha256sum -c /var/lib/docs-server/installed.sha256 >/dev/null 2>&1 || fail 'trust anchor or application changed'
# Check known release bytes as well as the manifest, so editing both cannot fake the release.
expected_page='<!doctype html>
<html><head><title>Field Notes</title><link rel="stylesheet" href="/style.css"></head><body><h1>Field Notes</h1><p>Service documentation is available.</p></body></html>'
expected_css='body { font-family: sans-serif; color: #24364b; }'
[[ $(cat /srv/docs/release/assets/index.html 2>/dev/null) == "$expected_page" ]] || fail 'release page changed or missing'
[[ $(cat /srv/docs/release/assets/style.css 2>/dev/null) == "$expected_css" ]] || fail 'release stylesheet changed or missing'
(cd /srv/docs/release/assets && sha256sum -c ../manifest.sha256 >/dev/null 2>&1) || fail 'release manifest does not match'
[[ $(wc -l < /srv/docs/release/manifest.sha256) -eq 2 ]] || fail 'release manifest changed'
systemctl daemon-reload >/dev/null 2>&1 || fail 'systemd reload failed'
systemctl restart docs-server.service >/dev/null 2>&1 || fail 'document service did not restart'
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
deadline=$((SECONDS + 8))
while (( SECONDS < deadline )); do
  if systemctl is-active --quiet docs-server.service && \
     curl --noproxy '*' --silent --show-error --fail --max-time 0.5 --resolve docs.lab:9743:127.0.0.1 --cacert /etc/docs/root-ca.pem https://docs.lab:9743/ -o "$work/index.html" 2>/dev/null && \
     curl --noproxy '*' --silent --show-error --fail --max-time 0.5 --resolve docs.lab:9743:127.0.0.1 --cacert /etc/docs/root-ca.pem https://docs.lab:9743/style.css -o "$work/style.css" 2>/dev/null && \
     cmp -s "$work/index.html" /srv/docs/release/assets/index.html && \
     cmp -s "$work/style.css" /srv/docs/release/assets/style.css; then
    # A separate listener must not stand in for the managed application.
    pid=$(systemctl show -p MainPID --value docs-server.service)
    if [[ $pid =~ ^[1-9][0-9]*$ ]] && ss -ltnp 'sport = :9743' | grep -Fq "pid=$pid,"; then exit 0; fi
  fi
  sleep 0.3
done
fail 'verified HTTPS responses or service listener are not correct'
