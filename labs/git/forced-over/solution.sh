#!/usr/bin/env bash
# SPOILER: replay the lost work after the current shared history.
set -euo pipefail
repo=/home/learner/inventory
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# The previous remote-tracking tip retains the complete missing sequence.
old=$(git_repo rev-parse 'origin/develop@{1}')
git_repo switch develop >/dev/null
git_repo reset --hard origin/develop >/dev/null
git_repo cherry-pick "$old~2" "$old~1" "$old" >/dev/null
git_repo push origin develop >/dev/null 2>&1
