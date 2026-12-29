#!/usr/bin/env bash
# SPOILER: inspect the requested result without changing the repositories.
set -uo pipefail
repo=/home/learner/exporter
origin=/srv/git/exporter.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Branches and the previous release must keep their original objects.
for where in git_repo git_origin; do
  [[ $($where rev-parse refs/heads/main) == 2c46502c959ec6933cb5cd845d3d36cbf0a8063a ]] || fail 'Main has changed.'
  [[ $($where rev-parse refs/tags/v3.1.0) == 6c301c375f9974b9ecb953f3e04f37967e6c5a0f ]] || fail 'The earlier release tag has changed.'
  [[ $($where cat-file -t refs/tags/v3.2.0) == tag ]] || fail 'The 3.2.0 release tag is not annotated.'
  [[ $($where rev-parse 'refs/tags/v3.2.0^{}') == a05d4d3d81b6d9bacffcde9131f5f68420bb9f38 ]] || fail 'The 3.2.0 release tag does not point to the release commit.'
done
