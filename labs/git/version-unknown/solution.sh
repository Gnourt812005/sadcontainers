#!/usr/bin/env bash
# SPOILER: make CI retain the history and tags needed by the version program.
set -euo pipefail
repo=/home/learner/agent
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Publish the complete checkout configuration.
sed -i 's/ --depth 1 --no-tags//' "$repo/ci/run.sh"
chown learner:learner "$repo/ci/run.sh"
git_repo add ci/run.sh
git_repo commit -m 'Use full history for CI versions' >/dev/null
git_repo push origin main >/dev/null 2>&1
