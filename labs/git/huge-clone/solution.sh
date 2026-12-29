#!/usr/bin/env bash
# SPOILER: remove both historic export paths from every published line.
set -euo pipefail
repo=/home/learner/handbook
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Include the maintained release line and keep every commit's other changes.
git_repo branch release/1.x origin/release/1.x
FILTER_BRANCH_SQUELCH_WARNING=1 git_repo filter-branch --force \
  --index-filter 'git rm --cached --ignore-unmatch -- exports/desk-dump.bin archive/desk-export.bin' \
  --tag-name-filter cat -- --all >/dev/null

# The team approved replacing all published branches and tags together.
git_repo push --force origin main release/1.x --tags >/dev/null 2>&1
