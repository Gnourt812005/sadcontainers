#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
f=/var/log/syncd/activity.log
[[ -f $f ]] || { echo "the log file was deleted"; exit 1; }
before=$(stat -c %s "$f"); sleep 3; after=$(stat -c %s "$f")
[[ $before == "$after" ]] || { echo "the file is still growing"; exit 1; }
# Paused (SIGSTOP) writers still hold the file open: that's not "stopped for good".
if fuser "$f" >/dev/null 2>&1; then echo "a process still holds the file open"; exit 1; fi
