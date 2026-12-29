#!/usr/bin/env bash
# SPOILER: inspect the requested outcome without changing the clone.
set -uo pipefail
repo=/home/learner/dashboard
origin=/srv/git/dashboard.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve history, project contents and the recorded submodule revision.
base=cc468f02371b8b03716fb750cf1dea0ff65f72df
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original main history is missing.'
git_origin diff --quiet "$base" "$tip" -- . ':(exclude).gitmodules' || fail 'The dashboard project or theme revision has changed.'
original_modules=$(git_origin show "$base:.gitmodules" | sed '/^[[:space:]]*url[[:space:]]*=/d')
published_modules=$(git_origin show "$tip:.gitmodules" | sed '/^[[:space:]]*url[[:space:]]*=/d')
[[ $original_modules == "$published_modules" ]] || fail 'The dashboard project settings have changed.'
[[ $(git_origin ls-tree "$tip" vendor/theme) == "$(git_origin ls-tree "$base" vendor/theme)" ]] || fail 'The recorded theme revision has changed.'

# Both the current checkout and a new recursive checkout must build.
as_learner "$repo/build.sh" >/dev/null || fail 'The dashboard does not build in your clone.'
tmp=$(mktemp -d) || fail 'The published project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp"
as_learner git clone --recurse-submodules "$origin" "$tmp/clone" >/dev/null || fail 'The theme is unavailable in a fresh recursive clone.'
as_learner "$tmp/clone/build.sh" >/dev/null || fail 'The dashboard does not build in a fresh recursive clone.'
