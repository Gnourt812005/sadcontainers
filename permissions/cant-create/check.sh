#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Uses a fresh login shell for learner (runuser -l), like a new SSH session would.
# A new name each run, so a directory fixed by hand earlier cannot pass.
probe="/home/learner/probe-$RANDOM$RANDOM"
out=$(runuser -l learner -c "mkdir '$probe' && ls '$probe' >/dev/null && echo one > '$probe/f' && echo two >> '$probe/f' && cat '$probe/f'" 2>&1) || rc=$?
rm -rf "$probe"   # as root: cleans up even when learner's permissions are wrong
[[ ${rc:-0} == 0 ]] || { echo "a new login shell cannot create and write files in a new directory: $out"; exit 1; }
[[ $out == $'one\ntwo' ]] || { echo "the file did not get the expected content: $out"; exit 1; }
