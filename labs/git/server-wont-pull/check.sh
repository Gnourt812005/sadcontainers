#!/usr/bin/env bash
# SPOILER: verify the published tree and the server checkout.
set -uo pipefail
repo=/home/learner/intranet
origin=/srv/git/intranet.git
base=ba4ddc34df69995fbd42441254ac17c0b633ecdd
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# The server and published branch must contain the original upstream history.
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original upstream history is missing.'
[[ -z $(git_repo status --porcelain --untracked-files=all) ]] || fail 'The server working tree is not clean.'
[[ $(git_repo symbolic-ref --short HEAD) == main ]] || fail 'The server is not on main.'

# Only the emergency setting may differ from the upstream tree.
git_origin diff --quiet "$base" "$tip" -- . ':(exclude)config/app.conf' || fail 'The published project differs from the upstream project.'
config=$(git_origin show "$tip:config/app.conf") || fail 'The published configuration is missing.'
expected=$(git_origin show "$base:config/app.conf" | sed 's/^max_upload_mb=20$/max_upload_mb=50/')
[[ $config == "$expected" ]] || fail 'The published configuration does not retain the required settings.'

# Run the unchanged project check against the committed tree.
tmp=$(mktemp -d) || fail 'The published project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The published project could not be inspected.'
(cd "$tmp" && bash ./healthcheck.sh </dev/null >/dev/null 2>&1) || fail 'The published intranet health check does not pass.'
