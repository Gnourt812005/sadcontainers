#!/usr/bin/env bash
# SPOILER: inspect the requested shared outcome without changing the clone.
set -uo pipefail
repo=/home/learner/portal
origin=/srv/git/portal.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Compare complete trees and reject merged histories.
base=444c3daad6b91dced6c17cf75ffe4f922316e206
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
for feature in dark-mode avatars; do
  tip=$(git_origin rev-parse "refs/heads/feature/$feature") || fail 'A shared feature branch is missing.'
  git_origin merge-base --is-ancestor "$base" "$tip" || fail 'A feature branch is missing the original main history.'
  [[ -z $(git_origin rev-list --merges "$base..$tip") ]] || fail 'A feature branch contains a merge.'
  expected=6e9a7f484a8611de5c92310b3435ba4bde546beb
  [[ $feature == avatars ]] && expected=123220697e2d53e4b903cba34151adc9ef31e5ae
  [[ $(git_origin rev-parse "$tip^{tree}") == "$expected" ]] || fail 'A feature branch does not contain exactly its complete feature.'
done
