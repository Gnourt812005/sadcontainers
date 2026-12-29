#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
f=/var/log/syncd/activity.log
for pid in $(fuser "$f" 2>/dev/null); do
  parent=$(ps -o ppid= -p "$pid" | tr -d ' ')
  kill "$parent" "$pid"   # the parent first would also work; killing both is the point
done
sleep 1
