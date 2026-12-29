#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/timesheet
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Rewrite the unpublished series with the correct committer and original authors.
git_repo config --unset user.name
git_repo config --unset user.email
base=$(git_repo rev-parse origin/main)
GIT_SEQUENCE_EDITOR=: git_repo rebase -i --exec 'git commit --amend --no-edit --author="$(if [ "$(git show -s --format=%ae HEAD)" = maya@example.test ]; then echo "Maya Chen <maya@example.test>"; else echo "Sam Learner <sam@example.test>"; fi)"' "$base" </dev/null >/dev/null 2>&1
git_repo push origin main >/dev/null 2>&1
