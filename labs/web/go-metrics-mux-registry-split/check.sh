#!/usr/bin/env bash
# SPOILER: query Prometheus around real API requests, including after a restart.
set -uo pipefail
fail() { echo "$1"; exit 1; }
query() {
  curl --noproxy '*' -fsS --max-time 1 --get --data-urlencode "query=$1" http://127.0.0.1:9090/api/v1/query 2>/dev/null |
    sed -n 's/.*"value":\[[^,]*,"\([^"]*\)"\].*/\1/p'
}
systemctl restart parcel-api.service >/dev/null 2>&1 || fail 'the API service did not restart'
systemctl is-active --quiet parcel-prometheus.service || fail 'Prometheus is not running'
# A scrape must establish both target health and a counter baseline.
before=
for _ in {1..12}; do
  up=$(query 'up{job="parcel-api",instance="127.0.0.1:8865"}')
  before=$(query 'parcel_api_requests_total{job="parcel-api",instance="127.0.0.1:8865"}')
  [[ $up == 1 && $before == 0 ]] && break
  sleep 0.5
done
[[ ${up:-} == 1 && $before == 0 ]] || fail 'Prometheus has not scraped a healthy target with the request counter'
for _ in {1..7}; do
  body=$(curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8865/api/parcel 2>/dev/null) || fail 'the parcel API request failed'
  [[ $body == 'parcel ready' ]] || fail 'the parcel API returned an unexpected response'
done
for _ in {1..6}; do
  after=$(query 'parcel_api_requests_total{job="parcel-api",instance="127.0.0.1:8865"}')
  if [[ $after =~ ^[0-9]+([.][0-9]+)?$ ]] && awk -v a="$after" -v b="$before" 'BEGIN { exit !(a-b >= 7) }'; then
    exit 0
  fi
  sleep 0.5
done
fail 'Prometheus did not observe the seven API requests'
