#!/usr/bin/env bash
# SPOILER: inspect the requested outcome without changing the clone.
set -uo pipefail
repo=/home/learner/site-tools
origin=/srv/git/site-tools.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve history and all file contents while checking the recorded modes.
base=bb0b4c7829565bfca92d6b88884930fe8187370f
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original main history is missing.'
for f in README.md deploy.sh lib/common.sh lib/preflight.sh; do
  [[ $(git_origin rev-parse "$base:$f") == $(git_origin rev-parse "$tip:$f") ]] || fail 'The published file contents have changed.'
done
[[ $(git_origin ls-tree -r "$tip" | awk '$1 == "100755" {print $4}') == $'deploy.sh\nlib/preflight.sh' ]] || fail 'The published executable permissions are incorrect.'
[[ $(git_origin ls-tree -r "$tip" | wc -l) == 4 ]] || fail 'The published project files have changed.'

# A fresh checkout exposes the modes that another user receives.
tmp=$(mktemp -d) || fail 'The published project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp"
as_learner git clone "$origin" "$tmp/clone" >/dev/null || fail 'The published project could not be inspected.'
as_learner "$tmp/clone/deploy.sh" >/dev/null || fail 'Deployment does not run in a fresh clone.'
