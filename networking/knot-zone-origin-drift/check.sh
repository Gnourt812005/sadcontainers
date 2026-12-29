#!/usr/bin/env bash
# SPOILER: require persistent authoritative DNS and real dual-stack site responses.
set -u
fail() { echo "$1"; exit 1; }
[[ $(sha256sum /etc/nginx/nginx.conf 2>/dev/null | cut -d' ' -f1) == 36a756f3cc66d11ce35046dba482fe6ed8c4594e55be88f77817d93210c225f7 ]] || fail 'the web-server configuration changed'
if grep -Eiq '(^|[[:space:]])(manual|events)\.lab\.test([[:space:]#]|$)' /etc/hosts; then
  fail 'a site has a hosts-file override'
fi
systemctl restart knot >/dev/null 2>&1 || fail 'DNS service failed to restart'
systemctl is-active --quiet nginx || fail 'the web service is not active'
for attempt in {1..4}; do
  ok=1
  for host in manual events; do
    a=$(dig +time=1 +tries=1 +short @127.0.0.1 "$host.lab.test" A | tail -n 1)
    [[ $a == 127.0.0.1 ]] || { ok=0; break; }
    aaaa=$(dig +time=1 +tries=1 +short @127.0.0.1 "$host.lab.test" AAAA | tail -n 1)
    [[ $aaaa == ::1 ]] || { ok=0; break; }
    if [[ $host == manual ]]; then expected='Manual site ready'; else expected='Events site ready'; fi
    for family in 4 6; do
      body=$(curl --noproxy '*' -sS -"$family" --max-time 1 "http://$host.lab.test:8753/" 2>/dev/null) || { ok=0; break; }
      [[ $body == "$expected" ]] || { ok=0; break; }
    done
    (( ok )) || break
  done
  (( ok )) && exit 0
  sleep 0.5
done
fail 'DNS answers or dual-stack site responses are incorrect'
