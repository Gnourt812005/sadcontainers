#!/usr/bin/env bash
# SPOILER: writes a fresh random access log on every boot. Runs as root inside the lab via stdin.
# The learner never sees this file, but the scripts it writes must stay spoiler-free.
set -euo pipefail

export TZ=UTC   # printf %(...)T below formats in UTC, matching the +0000 in the log

dir=/var/log/shop
log=$dir/access.log
mkdir -p "$dir"

ips=(10.0.0.11 10.0.0.12 10.0.1.40 192.168.7.23 172.16.4.9 203.0.113.50 198.51.100.7 10.0.2.88)
paths=(/ /products /products/42 /products/512 /cart /checkout /api/v1/items?page=530 /static/app.css /search /account/login)
agents=("Mozilla/5.0 (X11; Linux x86_64)" "curl/8.5.0" "Go-http-client/2.0" "Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X)")
# Real clients sometimes send a raw space inside the request line. The log keeps it,
# so a line can have more space-separated words than a normal one.
rawreqs=("POST /api/cart add HTTP/1.1" "GET /search cheap shoes HTTP/1.1" "GET /products/88 large HTTP/1.1")

t=$(date -u -d '2026-12-20 06:00:00' +%s)
# Build the whole file in one pass: the loop uses only bash builtins, so it stays fast.
for ((i = 0; i < 4000; i++)); do
  t=$((t + RANDOM % 4))
  printf -v ts '%(%d/%b/%Y:%H:%M:%S)T' "$t"

  r=$((RANDOM % 100))
  if   ((r < 68)); then st=200; sz=$((RANDOM % 9000 + 200))
  elif ((r < 76)); then st=304; sz=0
  elif ((r < 84)); then st=404; sz=$((RANDOM % 600 + 120))
  elif ((r < 88)); then st=301; sz=$((RANDOM % 200))
  elif ((r < 92)); then st=400; sz=$((RANDOM % 300))
  elif ((r < 94)); then st=500; sz=$((RANDOM % 1500))
  elif ((r < 96)); then st=502; sz=$((RANDOM % 1500))
  elif ((r < 98)); then st=503; sz=$((RANDOM % 1500))
  else                  st=504; sz=$((RANDOM % 1500))
  fi

  if ((RANDOM % 10 == 0)); then
    req=${rawreqs[RANDOM % ${#rawreqs[@]}]}
  else
    req="GET ${paths[RANDOM % ${#paths[@]}]} HTTP/1.1"
  fi

  ref=-
  ((RANDOM % 3 == 0)) && ref="https://shop.example.test${paths[RANDOM % ${#paths[@]}]}"
  printf '%s - - [%s +0000] "%s" %s %s "%s" "%s"\n' \
    "${ips[RANDOM % ${#ips[@]}]}" "$ts" "$req" "$st" "$sz" "$ref" "${agents[RANDOM % ${#agents[@]}]}"
done > "$log"

chmod 755 "$dir"
chmod 644 "$log"
