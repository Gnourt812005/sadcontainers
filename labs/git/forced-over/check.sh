#!/usr/bin/env bash
# SPOILER: inspect the requested shared outcome without changing the clone.
set -uo pipefail
repo=/home/learner/inventory
origin=/srv/git/inventory.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Keep the published replacement history and the shared main intact.
base=2d62aa19f2d999a9d9bc382da0e7ac85f5f18632
ravi=d566ea0de88a2a41b6c04edfbbba4a9857cfb6e3
tip=$(git_origin rev-parse refs/heads/develop) || fail 'Origin develop is missing.'
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
[[ $(git_repo rev-parse refs/heads/develop) == "$tip" ]] || fail 'Local develop does not match origin develop.'
git_origin merge-base --is-ancestor "$ravi" "$tip" || fail 'Ravi’s shared history is missing.'

# Each recovered change must retain its author and subject and survive in the tree.
for entry in 'Sam Learner <sam@example.test>|Raise reorder threshold' 'Nina Park <nina@example.test>|Review stock hourly' 'Nina Park <nina@example.test>|Send stock alerts by email'; do
  git_origin log --format='%an <%ae>|%s' "$tip" | grep -Fx "$entry" >/dev/null || fail 'A recovered commit is missing or has the wrong author.'
done
config=$(git_origin show "$tip:settings.conf") || fail 'The inventory settings are missing.'
for entry in 'warehouse=central' 'batch=large' 'threshold=12' 'review=hourly' 'alerts=email'; do
  [[ $(printf '%s
' "$config" | grep -Fxc "$entry") == 1 ]] || fail 'The inventory changes are incomplete.'
done
