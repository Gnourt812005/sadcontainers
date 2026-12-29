#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/scheduler
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Locate the value transition in history and record its full commit ID.
git_repo log -S 'request_timeout=5' --format=%H -- scheduler.conf > /home/learner/answer.txt
chown learner:learner /home/learner/answer.txt
