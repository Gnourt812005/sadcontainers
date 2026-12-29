#!/usr/bin/env bash
# SPOILER: inspect the published fix and the restored unfinished work.
set -uo pipefail
repo=/home/learner/storefront
origin=/srv/git/storefront.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the feature history and the original main parent.
base=69a330321f186299a35d6990a7cc24a33bcd79d7
feature=ef81e615df6abef570937b276b72aaa78f195741
[[ $(git_origin rev-parse refs/heads/feature/search) == "$feature" && $(git_repo rev-parse refs/heads/feature/search) == "$feature" ]] || fail 'The search branch history has changed.'
[[ $(git_repo symbolic-ref --short HEAD) == feature/search ]] || fail 'The search branch is not checked out.'

# The published commit must contain only the support correction.
tip=$(git_origin rev-parse refs/heads/main)
[[ $(git_origin show -s --format=%P "$tip") == "$base" ]] || fail 'Origin main does not have exactly one new commit.'
[[ $(git_origin diff --name-only "$base" "$tip") == config/site.env ]] || fail 'The published fix changes more than the support address.'
[[ $(git_origin show "$tip":config/site.env) == $'support_email=help@shop.example.test\nsearch_enabled=false' ]] || fail 'The published support configuration is incorrect.'

# Both pieces of unfinished work must remain available.
[[ $(cat "$repo/config/site.env" 2>/dev/null) == $'support_email=old@shop.example.test\nsearch_enabled=true\nsearch_mode=prefix' ]] || fail 'The unfinished configuration edit is missing.'
[[ $(cat "$repo/search-notes.txt" 2>/dev/null) == 'Search should include product names.' ]] || fail 'The unfinished search notes are missing.'
[[ -z $(git_repo ls-files -- search-notes.txt) ]] || fail 'The search notes are not uncommitted.'

# A stash alone does not count as restored work.
[[ -z $(git_repo stash list) ]] || fail 'Saved unfinished work remains in the stash.'
