#!/usr/bin/env bash
# SPOILER: inspect the requested result without changing the repository.
set -uo pipefail
repo=/home/learner/alerts
origin=/srv/git/alerts.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the shared history and release tags.
base=3b486d1106173b120791ca6172b2c6e1c124a03a
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original main history is missing.'
for pair in 'v2.0 eda00e39f807ce85b1d72c9936808ff27b5d3115' 'v2.1 66a2c694f1474e07f77afe9e88a5a4fd14da1fbb' 'v2.2-rc1 c8f11b970f30795ae70aa7e5e415028b929deada'; do
  read -r tag expected <<< "$pair"
  [[ $(git_origin rev-parse "refs/tags/$tag") == "$expected" && $(git_repo rev-parse "refs/tags/$tag") == "$expected" ]] || fail 'A release tag has changed.'
done

# Compare the complete tree except for the requested file.
git_origin diff --quiet "$base" "$tip" -- . ':(exclude)rules/disk.conf' || fail 'Other project files have changed.'
[[ $(git_origin rev-parse "$tip:rules/disk.conf") == $(git_origin rev-parse 'refs/tags/v2.1:rules/disk.conf') ]] || fail 'The disk rules do not match the latest full release.'
