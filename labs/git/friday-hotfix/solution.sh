#!/usr/bin/env bash
# SPOILER: carry both ticket changes onto the release.
set -euo pipefail
repo=/home/learner/refunds
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_repo cherry-pick "$(git_repo log main --format=%H --grep='PAY-311: reject')" "$(git_repo log main --format=%H --grep='PAY-311: allow')" >/dev/null
git_repo push origin release/2.4 >/dev/null 2>&1
