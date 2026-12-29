#!/usr/bin/env bash
# SPOILER: preserve the unfinished edit while moving the completed work.
set -euo pipefail
repo=/home/learner/pricing-api
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Keep the current worktree on the new branch while restoring main.
git_repo switch -c feature/bulk-discount >/dev/null
git_repo branch -f main origin/main
git_repo push -u origin feature/bulk-discount >/dev/null 2>&1
