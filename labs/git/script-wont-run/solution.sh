#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/site-tools
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Record executable bits despite the clone's file mode setting.
git_repo update-index --chmod=+x deploy.sh lib/preflight.sh
git_repo commit -m 'Make deployment scripts executable' >/dev/null
git_repo push origin main >/dev/null 2>&1
