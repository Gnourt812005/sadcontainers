#!/usr/bin/env bash
# SPOILER: check the requested outcome.
set -uo pipefail
repo=/home/learner/newsletter
origin=/srv/git/newsletter.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Protect the original shared history.
base=899f4821c19dd3e42d626a94cfab364005318b8c
[[ $(git_repo rev-parse refs/heads/main) == "$(git_origin rev-parse refs/heads/main)" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" refs/heads/main || fail 'The original main history is missing.'

# Check the shared files and the learner’s preserved local files.
[[ -z $(git_origin ls-tree -r --name-only refs/heads/main -- build config/local.env) ]] || fail 'Local output or settings remain in the shared project.'
for f in README.md build.sh config/local.env.example; do
  git_origin cat-file -e "refs/heads/main:$f" || fail 'A project source or example setting is missing.'
  git_origin diff --quiet "$base" refs/heads/main -- "$f" || fail 'A project source or example setting has changed.'
done
[[ -f $repo/build/index.html ]] || fail 'The local build output is missing.'
grep -Fxq 'site_name=Sam local edition' "$repo/config/local.env" 2>/dev/null || fail 'The local settings are missing.'
[[ -z $(git_repo status --porcelain --untracked-files=all) ]] || fail 'The working tree is not clean.'
git_repo check-ignore -q --no-index build/index.html && git_repo check-ignore -q --no-index config/local.env || fail 'Local output or settings are still visible as changes.'
