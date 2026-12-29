#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/newsletter
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Keep the local files while removing them from the shared tree.
git_repo rm -r --cached -- build config/local.env >/dev/null
git_repo commit -m 'Keep generated and local files out of the repository' >/dev/null
git_repo push origin main >/dev/null 2>&1
