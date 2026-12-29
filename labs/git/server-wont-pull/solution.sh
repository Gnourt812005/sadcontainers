#!/usr/bin/env bash
# SPOILER: save the emergency setting while bringing in upstream files.
set -euo pipefail
repo=/home/learner/intranet
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Keep the tracked edit and discard the temporary untracked page.
git_repo stash push -m 'Save upload limit' >/dev/null
rm "$repo/maintenance.html"
git_repo pull --ff-only >/dev/null 2>&1
git_repo stash pop >/dev/null

# Publish the emergency setting with the upstream changes.
git_repo add config/app.conf
git_repo commit -m 'Keep emergency upload limit' >/dev/null
git_repo push origin main >/dev/null 2>&1
