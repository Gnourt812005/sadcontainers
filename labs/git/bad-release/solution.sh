#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/checkout
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Undo the merged feature without rewriting the shared history.
merge=$(git_repo log --merges --format=%H --grep='^Merge express payment$' -1)
git_repo revert -m 1 --no-edit "$merge" >/dev/null
git_repo push origin main >/dev/null 2>&1
