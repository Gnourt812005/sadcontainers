#!/usr/bin/env bash
# SPOILER: inspect the requested result without changing the repositories.
set -uo pipefail
repo=/home/learner/deploy-notes
origin=/srv/git/deploy-notes.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# The two shared branch tips must remain as they were at boot.
[[ $(git_origin rev-parse refs/heads/main) == 42372940ede4fb05fdac0bf19f6ca511123921bd && $(git_repo rev-parse refs/heads/main) == 42372940ede4fb05fdac0bf19f6ca511123921bd ]] || fail 'Main has changed.'
[[ $(git_origin rev-parse refs/heads/feature/rollback) == 3ff16677c8f4a9cd63a6f8bc8671b584f50b6faf ]] || fail 'The shared rollback branch has changed.'
[[ $(git_repo symbolic-ref -q --short HEAD) == feature/rollback && $(git_repo rev-parse HEAD) == 3ff16677c8f4a9cd63a6f8bc8671b584f50b6faf ]] || fail 'The original rollback branch is not checked out.'

# An interrupted operation or tracked edits leave the restoration incomplete.
gitdir=$(git_repo rev-parse --absolute-git-dir) || fail 'The repository is unavailable.'
for state in rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD sequencer; do
  [[ ! -e $gitdir/$state ]] || fail 'An operation is still in progress.'
done
[[ -z $(git_repo status --porcelain --untracked-files=no) ]] || fail 'Tracked files still have changes.'
[[ -f $repo/todo.txt && $(cat "$repo/todo.txt" 2>/dev/null) == 'Ask operations to review the rollback plan.' ]] || fail 'The original todo note is missing.'
[[ $(git_repo ls-files -- todo.txt) == '' ]] || fail 'The todo note is not untracked.'
