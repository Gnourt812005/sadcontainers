#!/usr/bin/env bash
# SPOILER: verify restart, the real service response, and private-directory access.
set -u

fail() { echo "$1"; exit 1; }
command -v nginx >/dev/null || fail "nginx is unavailable"
timeout 7 systemctl restart nginx >/dev/null 2>&1 || fail "nginx could not restart"
systemctl is-active --quiet nginx || fail "nginx is not active"
pid=$(systemctl show -p MainPID --value nginx)
[[ $pid =~ ^[1-9][0-9]*$ ]] && [[ $(readlink -f "/proc/$pid/exe") == /usr/sbin/nginx ]] || fail "nginx is not the service process"
# Compare the complete body, including its final newline.
expected=$(mktemp)
actual=$(mktemp)
trap 'rm -f "$expected" "$actual"' EXIT
cat > "$expected" <<'PAGE'
<!doctype html>
<html><body><h1>Help desk</h1><p>Contact the service team for assistance.</p></body></html>
PAGE
ok=0
for _ in {1..6}; do
  if curl --noproxy '*' --max-time 1 -fsS http://127.0.0.1:8491/ -o "$actual" 2>/dev/null && cmp -s "$expected" "$actual"; then
    ok=1
    break
  fi
  sleep 0.5
done
(( ok )) || fail "the help page is not being served"
[[ -d /srv/helpdesk/private && -f /srv/helpdesk/private/notes.txt ]] || fail "the private directory or its contents are missing"
if runuser -u www-data -- test -r /srv/helpdesk/private || runuser -u www-data -- test -r /srv/helpdesk/private/notes.txt; then
  fail "the nginx worker account can read private data"
fi
