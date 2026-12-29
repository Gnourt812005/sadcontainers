#!/usr/bin/env bash
# SPOILER: inspect the requested shared outcome without changing the clone.
set -uo pipefail
repo=/home/learner/shipping
origin=/srv/git/shipping.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the shared history, feature branch and original test.
base=dacfbb9eef9ad2f9553a9f68d2b9e77d0fbfe7e7
feature=9f9149f48de9e78b8d1b44c8397bb2e4cb1c82bd
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local main does not match origin main.'
[[ $(git_origin rev-parse refs/heads/feature/tracking) == "$feature" ]] || fail 'Origin feature tracking has changed.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The shared main history is missing.'
[[ $(git_origin rev-parse "$tip^{tree}") == 1670782e403fc35b3a04fd56faed5b07e1440a77 ]] || fail 'The published shipping project is incomplete.'

# Run the complete test from the published tree.
tmp=$(mktemp -d) || fail 'The published project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The published project could not be inspected.'
(cd "$tmp" && bash ./smoke.sh </dev/null >/dev/null 2>&1) || fail 'The published shipping smoke test does not pass.'
