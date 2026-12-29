#!/usr/bin/env bash
# SPOILER: restore the tracking changes on the current main.
set -euo pipefail
repo=/home/learner/shipping
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Reverse the earlier removal while retaining later main work.
removal=$(git_repo log --format='%H %s' main | sed -n '/ Revert "Merge tracking"$/s/ .*//p')
git_repo revert "$removal" --no-edit >/dev/null
git_repo push origin main >/dev/null 2>&1
