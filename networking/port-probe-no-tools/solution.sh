#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail

# Bash's /dev/tcp does the probing: connect, then wait up to 2 s for one byte.
# This is the same test check.sh uses, so a silent listener comes out as closed.
probe() {
  timeout 3 bash -c "exec 3<>/dev/tcp/127.0.0.1/$1 && read -r -n1 -t2 _ <&3" >/dev/null 2>&1 \
    && echo open || echo closed
}

# sort -n: numeric order, as the report requires.
sort -n /home/learner/ports.txt | while read -r port; do
  echo "$port $(probe "$port")"
done > /home/learner/port-report.txt
chown learner:learner /home/learner/port-report.txt
