#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Compare against the page the status port serves right now, bypassing any proxy.
f=/var/lib/status-snapshot/status.txt
want=$(mktemp)
curl -fsS --noproxy '*' http://127.0.0.1:8080/status.txt -o "$want" 2>/dev/null \
  || { echo "the status page is not answering on its local port"; exit 1; }
# Remove the old copy first, so a stale file can't pass for a fresh run.
rm -f "$f"
systemctl start status-snapshot.service 2>/dev/null \
  || { echo "status-snapshot.service failed to run"; exit 1; }
[[ -f $f ]] || { echo "the job did not create $f"; exit 1; }
cmp -s "$want" "$f" || { echo "the copy does not match the status page"; exit 1; }
