#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/alerts
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Restore only the released disk rules and publish the result.
git_repo restore --source=v2.1 -- rules/disk.conf
git_repo add rules/disk.conf
git_repo commit -m 'Restore released disk rules' >/dev/null
git_repo push origin main >/dev/null 2>&1
