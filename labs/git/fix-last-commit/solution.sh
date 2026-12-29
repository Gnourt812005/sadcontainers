#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/status-page
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Complete the existing change without staging the unfinished note.
git_repo add banner.css
git_repo commit --amend -m 'Add incident banner for OPS-181' >/dev/null
git_repo push -u origin feature/incident-banner >/dev/null 2>&1
