#!/usr/bin/env bash
# SPOILER: combine both histories before publishing.
set -euo pipefail
repo=/home/learner/runbooks
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_repo fetch origin >/dev/null 2>&1
git_repo rebase origin/main >/dev/null
git_repo push origin main >/dev/null 2>&1
