#!/usr/bin/env bash
# SPOILER: exercise the reader after restart and verify mutual TLS is still enforced.
set -uo pipefail
fail() { echo "$1"; exit 1; }
pki=/etc/etcd/reader-pki
# Stop the dependent first so restarting etcd does not also restart the reader.
systemctl stop config-reader.service || fail 'configuration reader could not stop'
systemctl restart config-etcd.service || fail 'configuration store could not restart'
rm -f /run/config-reader/banner /run/config-reader/banner.tmp
systemctl start config-reader.service || fail 'configuration reader could not start'
export ETCDCTL_API=3
for i in {1..16}; do
  if systemctl is-active --quiet config-reader.service &&
    [[ $(cat /run/config-reader/banner 2>/dev/null) == 'Northstar configuration ready' ]] &&
    [[ $(etcdctl --endpoints=https://127.0.0.1:12479 --cacert="$pki/ca.crt" --cert="$pki/reader.crt" --key="$pki/reader.key" --command-timeout=1s get /settings/banner --print-value-only 2>/dev/null) == 'Northstar configuration ready' ]]; then
    break
  fi
  (( i == 16 )) && fail 'reader or authenticated store did not return the seeded banner'
  sleep 0.3
done
if curl --silent --show-error --max-time 2 --cacert "$pki/ca.crt" https://127.0.0.1:12479/health >/dev/null 2>&1; then
  fail 'store accepts connections without a client certificate'
fi
echo 'reader retrieved the banner and client certificates are required'
