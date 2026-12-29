#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
set -uo pipefail

inbox=/srv/certs/inbox
ans=/home/learner/expiring.txt

# The inventory must be untouched: deleting or editing files would change the expected list.
(cd / && sha256sum -c --quiet /var/lib/cert-audit/manifest.sha256) >/dev/null 2>&1 \
  || { echo "the inventory in $inbox was changed"; exit 1; }
[[ $(find "$inbox" -type f | wc -l) == "$(wc -l < /var/lib/cert-audit/manifest.sha256)" ]] \
  || { echo "files were added to or removed from $inbox"; exit 1; }

# Expected: basenames of certificate files whose first certificate expires within 21 days
# (1814400 s) or has already expired. -checkend exits 1 in both cases.
expected=$(for f in "$inbox"/*; do
  grep -q 'BEGIN CERTIFICATE' "$f" || continue
  openssl x509 -in "$f" -noout -checkend 1814400 >/dev/null 2>&1 || basename "$f"
done | sort)

[[ -f $ans ]] || { echo "no answer file at $ans"; exit 1; }
got=$(sed 's/[[:space:]]*$//' "$ans" | sed '/^$/d' | sort)
[[ $got == "$expected" ]] || { echo "the list in $ans does not match the certificates due for renewal"; exit 1; }
