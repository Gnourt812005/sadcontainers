#!/usr/bin/env bash
# SPOILER: inspect the requested result without changing the repository.
set -uo pipefail
repo=/home/learner/status-page
origin=/srv/git/status-page.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Protect the original main and require a single corrected commit.
base=ebeb858eaa09a17428a870c197ddcefdc6a1e1cb
[[ $(git_origin rev-parse refs/heads/main) == "$base" && $(git_repo rev-parse refs/heads/main) == "$base" ]] || fail 'Main has changed.'
tip=$(git_repo rev-parse refs/heads/feature/incident-banner) || fail 'The local feature branch is missing.'
[[ $(git_origin rev-parse refs/heads/feature/incident-banner) == "$tip" ]] || fail 'The shared feature branch does not match the local branch.'
[[ $(git_repo show -s --format=%P "$tip") == "$base" && $(git_repo show -s --format=%s "$tip") == 'Add incident banner for OPS-181' ]] || fail 'The feature branch does not have the requested single commit.'
[[ $(git_repo rev-parse "$tip^{tree}") == 24b20e3076fb686d0ccae0855c7f29c2177f65ff ]] || fail 'The committed banner files are incomplete or contain unrelated changes.'

# The note must remain visible and outside the commit and index.
git_repo diff --cached --quiet -- README.md || fail 'The unfinished note is not uncommitted in the working tree.'
git_repo diff -- README.md | grep -Fx '+Review: confirm the support contact before launch.' >/dev/null || fail 'The unfinished note is missing from the working tree.'
