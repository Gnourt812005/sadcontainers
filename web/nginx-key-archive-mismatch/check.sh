#!/usr/bin/env bash
# SPOILER: verify the restarted service, certificate identity, trust, and page.
set -euo pipefail
fail() { echo "$1"; exit 1; }
pki=/srv/docs-pki
nginx -t >/dev/null 2>&1 || fail 'nginx configuration is invalid'
systemctl restart nginx >/dev/null 2>&1 || fail 'nginx could not restart'
cert=$(mktemp)
trap 'rm -f "$cert"' EXIT
for _ in {1..18}; do
  if timeout 1 openssl s_client -connect 127.0.0.1:9453 -servername docs.lab.test -showcerts </dev/null 2>/dev/null | openssl x509 -out "$cert" 2>/dev/null; then
    break
  fi
  sleep 0.5
done
[[ -s $cert ]] || fail 'HTTPS did not present a certificate'
openssl verify -CAfile "$pki/ca/ca.crt" -verify_hostname docs.lab.test "$cert" >/dev/null 2>&1 || fail 'certificate is untrusted, expired, or has the wrong hostname'
# Compare canonical DER public keys so equivalent PEM encodings work.
expected=$(openssl pkey -pubin -in "$pki/site-public.pem" -outform DER 2>/dev/null | sha256sum | cut -d ' ' -f 1)
actual=$(openssl x509 -in "$cert" -pubkey -noout | openssl pkey -pubin -outform DER 2>/dev/null | sha256sum | cut -d ' ' -f 1)
[[ $actual == "$expected" ]] || fail 'certificate does not use the recorded public key'
body=$(curl --silent --show-error --fail --max-time 2 --noproxy '*' --resolve docs.lab.test:9453:127.0.0.1 --cacert "$pki/ca/ca.crt" https://docs.lab.test:9453/) || fail 'HTTPS request failed'
[[ $body == '<!doctype html>
<html><head><title>Field documentation</title></head><body><h1>Field documentation</h1><p>Operations guide is available.</p></body></html>' ]] || fail 'documentation page is incorrect'
