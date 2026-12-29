#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/dashboard
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Share the moved location, then initialize the recorded theme revision.
git_repo config -f .gitmodules submodule.vendor/theme.url /srv/git/theme.git
git_repo submodule sync >/dev/null
git_repo submodule update --init >/dev/null 2>&1
git_repo add .gitmodules
git_repo commit -m 'Update theme repository location' >/dev/null
git_repo push origin main >/dev/null 2>&1
