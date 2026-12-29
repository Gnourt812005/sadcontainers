#!/usr/bin/env bash
# SPOILER: generates a random access log with one clear busiest client. Runs as root inside the lab via stdin.
set -euo pipefail

log_dir=/var/log/webshop
log=$log_dir/access.log
mkdir -p "$log_dir"
rm -f "$log" /home/learner/busiest-client.txt

# 30 random unique client IPs, each with a random request count.
ips=(); counts=()
while (( ${#ips[@]} < 30 )); do
  ip="$((RANDOM%200+11)).$((RANDOM%256)).$((RANDOM%256)).$((RANDOM%250+1))"
  [[ " ${ips[*]} " == *" $ip "* ]] && continue
  ips+=("$ip"); counts+=("$((20+RANDOM%150))")
done

# Make one client the clear winner and another a close runner-up. Everyone else
# stays below the runner-up, so the answer is unique and a sloppy count is caught.
w=$((RANDOM%30)); r=$(( (w + 1 + RANDOM%29) % 30 ))
counts[w]=$((300+RANDOM%100))
counts[r]=$(( counts[w] - (8+RANDOM%20) ))

pairs=$(mktemp)
for i in "${!ips[@]}"; do echo "${ips[i]} ${counts[i]}"; done > "$pairs"

# Expand each "ip count" into log lines, then shuffle so the log is not grouped by client.
# Some lines get leading spaces, as a log shipper that pads its output would do.
awk 'BEGIN { srand(); split("/,/index.html,/api/items,/api/items/42,/static/app.js", p, ",") }
{
  for (i = 0; i < $2; i++) {
    pad = (rand() < 0.15) ? "  " : ""
    printf "%s%s - - [21/Dec/2026:%02d:%02d:%02d +0000] \"GET %s HTTP/1.1\" 200 %d\n",
      pad, $1, int(rand()*24), int(rand()*60), int(rand()*60), p[int(rand()*5)+1], int(rand()*4000)+100
  }
}' "$pairs" | shuf > "$log"
rm -f "$pairs"
chmod 755 "$log_dir"; chmod 644 "$log"
