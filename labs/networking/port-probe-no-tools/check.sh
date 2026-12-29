#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
set -uo pipefail

# Same test a learner can write with bash alone: connect, then wait up to 2 s for one byte.
# A silent listener connects fine but yields no byte, so it is "closed", not "open".
probe() {
  timeout 3 bash -c "exec 3<>/dev/tcp/127.0.0.1/$1 && read -r -n1 -t2 _ <&3" >/dev/null 2>&1 \
    && echo open || echo closed
}

# The states the lab's services really have. Only the report is judged, but the
# services must still be in these states, or the report could not be trusted.
expected=$(cat <<'E'
2222 open
3000 open
4040 closed
5050 closed
6379 closed
8081 open
E
)

while read -r port want; do
  [[ $(probe "$port") == "$want" ]] || { echo "port $port is no longer as the lab set it up: leave the services running"; exit 1; }
done <<<"$expected"

report=/home/learner/port-report.txt
[[ -f $report ]] || { echo "there is no report at $report"; exit 1; }
[[ "$(cat "$report")" == "$expected" ]] \
  || { echo "the report does not match: one 'PORT open|closed' line per port, sorted by port number"; exit 1; }
