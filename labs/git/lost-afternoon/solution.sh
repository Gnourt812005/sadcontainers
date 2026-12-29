#!/usr/bin/env bash
# SPOILER: recover the lost commits while retaining the later one.
set -euo pipefail
repo=/home/learner/invoicer
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
# The reflog still names the last lost commit after the reset.
lost=$(git_repo reflog --format='%H %gs' feature/pdf | awk '$0 ~ /commit: Finish the HTML invoice/ {if (!found++) print $1}')
git_repo cherry-pick "origin/main..$lost" >/dev/null
