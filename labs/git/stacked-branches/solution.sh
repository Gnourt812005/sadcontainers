#!/usr/bin/env bash
# SPOILER: replay only the export commits and adapt the caller to the reviewed API.
set -euo pipefail
repo=/home/learner/ledger
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# The first export commit's parent is the end of the retired parser work.
git_repo switch feature/export >/dev/null
git_repo rebase --onto origin/main feature/export~3 >/dev/null

# Keep the caller adjustment in the last export change, retaining three commits.
sed -i 's/read_entry /decode_record /' "$repo/export.sh"
chown learner:learner "$repo/export.sh"
git_repo add export.sh
git_repo commit --amend --no-edit >/dev/null
git_repo push --force-with-lease origin feature/export >/dev/null 2>&1
