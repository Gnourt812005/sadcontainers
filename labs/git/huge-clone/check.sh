#!/usr/bin/env bash
# SPOILER: inspect published history and the size of a fresh full clone.
set -uo pipefail
origin=/srv/git/handbook.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Metadata signatures preserve every commit and its order while allowing new IDs.
for ref in refs/heads/main refs/heads/release/1.x refs/tags/v1.0 refs/tags/v1.1; do
  case "$ref" in
    refs/heads/main)
      metadata=76368ff97f3fcede9bea4313fbd3c0941ca9cccf6d7ddb315a2acf7e6ac0525f
      tree=50699fd82732f83d075d253eb3e3cbf330223204 ;;
    refs/tags/v1.0)
      metadata=1c9e3b70a9585e484db1a96296205184565a7f9015fdd261a8bbe3b94ac40054
      tree=34e7a7d5b14f409a1daccce14ce4656b5119ec9f ;;
    *)
      metadata=a9e2a1a3ce4b66b916b3a2e835b9ce101dd605e54e1852687b8c9e9c381575f7
      tree=c3db406a512e01aedadd15f8a342e2c2e82f165f ;;
  esac
  git_origin rev-parse --verify "$ref^{commit}" >/dev/null || fail 'A required published branch or tag is missing.'
  actual=$(git_origin log --reverse --format='%an <%ae>|%aI|%s' "$ref" | sha256sum 2>/dev/null) || fail 'Published history could not be inspected.'
  [[ ${actual%% *} == "$metadata" ]] || fail 'Published commit counts, order, subjects or author details have changed.'
  [[ $(git_origin rev-parse "$ref^{tree}") == "$tree" ]] || fail 'Files at a published branch or tag tip have changed.'
done

# A real transfer excludes unreachable server objects but includes every branch and tag.
tmp=$(mktemp -d 2>/dev/null) || fail 'A fresh clone could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp" 2>/dev/null || fail 'A fresh clone could not be inspected.'
as_learner git clone --no-local "$origin" "$tmp/handbook" >/dev/null || fail 'Origin does not provide a complete fresh clone.'
size=$(du -sb "$tmp/handbook" 2>/dev/null) || fail 'The fresh clone size could not be measured.'
read -r bytes _ <<< "$size"
[[ $bytes =~ ^[0-9]+$ && $bytes -lt 2000000 ]] || fail 'A fresh full clone still takes at least 2 MB on disk.'
