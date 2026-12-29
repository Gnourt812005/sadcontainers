#!/usr/bin/env bash
# SPOILER: rebuild the two changes on the current shared main.
set -euo pipefail
repo=/home/learner/reports
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
# Rebuild the delivered work on the current shared base.
git_repo fetch origin >/dev/null 2>&1
git_repo reset --mixed origin/main >/dev/null
rm -f "$repo/debug.log"
git_repo add src
git_repo commit -m 'Implement CSV export' >/dev/null
# Publish the documentation separately for review.
git_repo add docs
git_repo commit -m 'Document CSV export' >/dev/null
git_repo push --force-with-lease origin feature/csv-export >/dev/null 2>&1
