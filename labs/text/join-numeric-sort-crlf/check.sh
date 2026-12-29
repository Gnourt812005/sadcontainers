#!/usr/bin/env bash
# SPOILER: validate the exports and rebuild against original and new records.
set -euo pipefail
fail() { echo "$1"; exit 1; }
cd /srv/reconcile || fail 'reconciliation directory is missing'
inputs_unchanged() {
  printf '10\n2\n01\n1\nA7\na7\n30\n' | cmp -s - accounts.tsv &&
    printf '2\tvalve\r\n10\tpump\r\n01\tgasket\r\n1\tseal\r\nA7\tmotor\r\na7\tfilter\r\n99\tspare\r\n' | cmp -s - details.tsv
}
inputs_unchanged || fail 'source exports have changed'
[[ -x build-report ]] || fail 'report builder is missing or not executable'
./build-report >/dev/null 2>&1 || fail 'report builder failed'
inputs_unchanged || fail 'report builder changed the source exports'
printf '01\tgasket\n1\tseal\n10\tpump\n2\tvalve\nA7\tmotor\na7\tfilter\n' | cmp -s - report.tsv || fail 'report does not match the source exports'

# A fresh key tests that the report is generated from inputs, not a saved answer.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp accounts.tsv details.tsv "$tmp/"
printf '003\n' >> "$tmp/accounts.tsv"
printf '003\tprobe\r\n' >> "$tmp/details.tsv"
(cd "$tmp" && /srv/reconcile/build-report >/dev/null 2>&1) || fail 'report builder failed on another export'
printf '003\tprobe\n01\tgasket\n1\tseal\n10\tpump\n2\tvalve\nA7\tmotor\na7\tfilter\n' | cmp -s - "$tmp/report.tsv" || fail 'report builder does not handle another matching identifier'
printf '10\n2\n01\n1\nA7\na7\n30\n003\n' | cmp -s - "$tmp/accounts.tsv" || fail 'report builder changed an input'
printf '2\tvalve\r\n10\tpump\r\n01\tgasket\r\n1\tseal\r\nA7\tmotor\r\na7\tfilter\r\n99\tspare\r\n003\tprobe\r\n' | cmp -s - "$tmp/details.tsv" || fail 'report builder changed an input'
