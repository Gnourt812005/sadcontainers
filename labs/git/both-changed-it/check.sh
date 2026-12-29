#!/usr/bin/env bash
# SPOILER: check the requested outcome.
set -uo pipefail
repo=/home/learner/gateway
origin=/srv/git/gateway.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Protect the original shared history.
base=0ed017d6c3895d562ffacbb758998fdecf6b4014
tip=$(git_origin rev-parse refs/heads/feature/timeouts) || fail 'The shared feature branch is missing.'
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The platform team history is missing from the feature branch.'
git_origin diff --quiet "$base" "$tip" -- validate.sh || fail 'The shared validator has changed.'

# Require each upstream and both requested orders settings.
config=$(git_origin show "$tip:gateway.conf") || fail 'The shared gateway settings are missing.'
for entry in 'orders timeout_s=45 retries=4' 'users timeout_s=20 retries=2' 'catalog timeout_s=25 retries=2' 'search timeout_s=15 retries=3' 'billing timeout_s=35 retries=2' 'inventory timeout_s=40 retries=3' 'metrics timeout_s=10 retries=1' 'reports timeout_s=60 retries=3'; do
  [[ $(printf '%s\n' "$config" | grep -Fxc "$entry") == 1 ]] || fail 'The upstream settings are incomplete or invalid.'
done
for name in orders users catalog search billing inventory metrics reports; do
  [[ $(printf '%s\n' "$config" | grep -c "^$name ") == 1 ]] || fail 'The upstream settings are incomplete or invalid.'
done

# Validate the pushed tree without touching the learner's working copy.
tmp=$(mktemp -d) || fail 'The pushed project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The pushed project could not be inspected.'
(cd "$tmp" && bash ./validate.sh </dev/null >/dev/null 2>&1) || fail 'The pushed gateway configuration does not pass validation.'
