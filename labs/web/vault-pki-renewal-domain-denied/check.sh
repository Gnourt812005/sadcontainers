#!/usr/bin/env bash
# SPOILER: validate real TLS, Vault issuance boundaries, and restart persistence.
set -euo pipefail
fail() { echo "$*"; exit 1; }
export VAULT_ADDR=http://127.0.0.1:8200
export VAULT_TOKEN="$(cat /root/.vault-token)"
unset VAULT_NAMESPACE
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ca=/var/lib/docs-baseline/ca.pem

systemctl is-active --quiet vault.service || fail 'The certificate authority is unavailable.'
curl --noproxy '*' -fsS --max-time 1 "$VAULT_ADDR/v1/pki/ca/pem" > "$work/ca.pem" \
    || fail 'The seeded certificate authority is unavailable.'
openssl x509 -in "$ca" -outform DER > "$work/expected.der" 2>/dev/null \
    || fail 'The original trust anchor is missing.'
openssl x509 -in "$work/ca.pem" -outform DER > "$work/current.der" 2>/dev/null \
    || fail 'The certificate authority returned an invalid certificate.'
cmp -s "$work/expected.der" "$work/current.der" || fail 'The seeded certificate authority changed.'

# Exercise the role independently: a hand-installed leaf alone is insufficient.
request() {
    curl --noproxy '*' -sS --max-time 1 -o "$work/reply.json" -w '%{http_code}' \
        -H "X-Vault-Token: $VAULT_TOKEN" -H 'Content-Type: application/json' \
        --data "$1" "$VAULT_ADDR/v1/pki/issue/documentation"
}
code=$(request '{"common_name":"docs.lab.test","ttl":"1h"}') || fail 'Certificate renewal could not be requested.'
[[ $code == 200 ]] && jq -e '.data.certificate and .data.private_key' "$work/reply.json" >/dev/null \
    || fail 'The documentation renewal request is still rejected.'
alien="probe-$(openssl rand -hex 6).unrelated.test"
for payload in \
    "{\"common_name\":\"$alien\",\"ttl\":\"1h\"}" \
    "{\"common_name\":\"docs.lab.test\",\"alt_names\":\"$alien\",\"ttl\":\"1h\"}"; do
    code=$(request "$payload") || fail 'The issuance restriction could not be checked.'
    [[ $code == 400 ]] && jq -e '.errors | length > 0' "$work/reply.json" >/dev/null \
        || fail 'The issuance role permits an unrelated hostname.'
done

probe() {
    curl --noproxy '*' --silent --show-error --fail --max-time 0.5 \
        --cacert "$ca" --resolve docs.lab.test:9463:127.0.0.1 \
        https://docs.lab.test:9463/ > "$work/page" 2>/dev/null \
        && cmp -s /var/lib/docs-baseline/index.html "$work/page"
}
probe || fail 'HTTPS does not serve the expected page with hostname and CA verification.'
nginx -t >/dev/null 2>&1 || fail 'The persistent nginx configuration is invalid.'
timeout 2 systemctl restart nginx.service || fail 'nginx could not restart.'
for _ in {1..4}; do
    if probe; then
        systemctl is-active --quiet nginx.service || fail 'nginx is not active.'
        exit 0
    fi
    sleep 0.1
done
fail 'Verified documentation HTTPS did not survive the nginx restart.'
