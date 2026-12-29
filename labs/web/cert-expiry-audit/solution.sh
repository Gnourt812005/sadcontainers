#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Judge each certificate file by its first certificate, and skip files that hold no certificate.
inbox=/srv/certs/inbox
for f in "$inbox"/*; do
  grep -q 'BEGIN CERTIFICATE' "$f" || continue
  openssl x509 -in "$f" -noout -checkend 1814400 >/dev/null 2>&1 || basename "$f"
done | sort > /home/learner/expiring.txt
chown learner:learner /home/learner/expiring.txt
