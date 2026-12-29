#!/usr/bin/env bash
# SPOILER: replay the feature work on the current team history.
set -euo pipefail
repo=/home/learner/notifier
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# The retry line needs both teams' values.
git_repo fetch origin >/dev/null 2>&1
git_repo rebase origin/main >/dev/null 2>&1 || :
sed -i '/^<<<<<<< /,/^>>>>>>> /c\retry_limit=5 retry_delay=30' "$repo/notify.conf"
chown learner:learner "$repo/notify.conf"
git_repo add notify.conf
GIT_EDITOR=true git_repo rebase --continue >/dev/null 2>&1
git_repo push --force-with-lease origin feature/sms >/dev/null 2>&1
