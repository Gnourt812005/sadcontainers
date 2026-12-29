#!/usr/bin/env bash
# SPOILER: inspect the requested result without changing the repository.
set -uo pipefail
repo=/home/learner/scheduler
origin=/srv/git/scheduler.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# The original shared and local branches must remain intact.
base=$(cat /srv/git/scheduler.tip 2>/dev/null) || fail 'The original scheduler history is unavailable.'
[[ $(git_origin rev-parse refs/heads/main) == "$base" && $(git_repo rev-parse refs/heads/main) == "$base" ]] || fail 'The scheduler main branch has changed.'
[[ -z $(git_repo status --porcelain --untracked-files=all) ]] || fail 'The scheduler working tree is not clean.'

# Recompute the transition from each commit and its parent.
answer=''
while read -r commit; do
  before=$(git_repo show "$commit^:scheduler.conf" | sed -n 's/^[[:space:]]*request_timeout=//p')
  after=$(git_repo show "$commit:scheduler.conf" | sed -n 's/^[[:space:]]*request_timeout=//p')
  if [[ $before == 30 && $after == 5 ]]; then answer=$commit; break; fi
done < <(git_repo rev-list "$base" -- scheduler.conf)
[[ -n $answer && $(cat /home/learner/answer.txt 2>/dev/null) == "$answer" ]] || fail 'The answer does not identify the timeout change.'
