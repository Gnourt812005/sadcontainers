#!/usr/bin/env bash
# SPOILER: require real alias/address answers and HTTP discovery across DNS restarts.
set -euo pipefail

# Bound the entire check, including service jobs and probes changed by a learner.
status=0
timeout 9s bash <<'CHECK' || status=$?
set -euo pipefail
fail() { echo "$*"; exit 1; }

if ! awk '
    { sub(/#.*/, ""); for (i = 2; i <= NF; i++) {
        name = tolower($i); sub(/\.$/, "", name)
        if (name == "cedar.test" || name ~ /\.cedar\.test$/) exit 1
    }}
' /etc/hosts; then
    fail 'private-zone hosts-file overrides must be removed'
fi

query() {
    local port=$1 name=$2 type=$3 expected=$4 answer records
    answer=$(dig @127.0.0.1 -p "$port" "$name" "$type" \
        +time=1 +tries=1 +noall +comments +answer 2>/dev/null) || return 1
    [[ $answer == *'status: NOERROR,'* ]] || return 1
    # The backend must actually be authoritative, rather than another cache.
    if [[ $port == 11653 ]]; then
        [[ $answer =~ flags:.*[[:space:]]aa[[:space:]\;] ]] || return 1
    fi
    records=$(awk -v owner="$name." -v type="$type" \
        '$1 == owner && $4 == type {print $5}' <<< "$answer")
    [[ $records == "$expected" ]]
}

verify_dns() {
    query 11553 gateway.cedar.test CNAME worker-7.cedar.test. &&
    query 11553 worker-7.cedar.test A 127.0.0.42 &&
    query 11653 gateway.cedar.test CNAME worker-7.cedar.test. &&
    query 11653 worker-7.cedar.test A 127.0.0.42
}

verify_http() {
    local answer address body
    # Resolve the full service name again: this is the address used for HTTP,
    # not an /etc/hosts result or a hardcoded substitute in an edited probe.
    answer=$(dig @127.0.0.1 -p 11553 gateway.cedar.test A \
        +time=1 +tries=1 +noall +answer) || return 1
    address=$(awk '$4 == "A" {print $5}' <<< "$answer")
    [[ $address == 127.0.0.42 ]] || return 1
    body=$(curl --noproxy '*' -fsS --max-time 1 \
        --resolve "gateway.cedar.test:18081:$address" \
        http://gateway.cedar.test:18081/ready 2>/dev/null) || return 1
    [[ $body == cedar-discovery-ready ]] || return 1
    body=$(/usr/local/bin/cedar-probe 2>/dev/null) || return 1
    [[ $body == cedar-discovery-ready ]]
}

verify_dns || fail 'private DNS must return the contract alias and address through both services'
verify_http || fail 'endpoint discovery must retrieve the contract HTTP body'

# This clears cached answers and verifies that repairs survive process replacement.
systemctl restart cedar-authority.service cedar-cache.service >/dev/null 2>&1 \
    || fail 'both DNS services must restart successfully'
ready=0
for attempt in {1..4}; do
    if verify_dns; then ready=1; break; fi
    sleep 0.1
done
[[ $ready == 1 ]] || fail 'private DNS answers did not recover after restarting both services'
verify_http || fail 'endpoint discovery failed after restarting both DNS services'
CHECK

if [[ $status == 124 || $status == 137 ]]; then
    echo 'DNS and endpoint discovery checks exceeded their time limit'
fi
exit "$status"
