#!/usr/bin/env bash
# SPOILER: compare the released tree and its preserved history.
set -uo pipefail
origin=/srv/git/refunds.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Pin the shared histories that must not be rewritten.
main=13d4c5ecb019972afb1eab518457e818932cef2a
release=0b653a77b5446c2ce2357b7b38f59391ba1160ee
[[ $(git_origin rev-parse refs/heads/main) == "$main" ]] || fail 'Origin main has changed.'
git_origin merge-base --is-ancestor "$release" refs/heads/release/2.4 || fail 'The original release history is missing.'

# Only the intended file may change, and its complete final contents must match.
[[ $(git_origin diff --name-only "$release" refs/heads/release/2.4) == refund.sh ]] || fail 'The release contains unintended changes or lacks the refund fix.'
[[ $(git_origin show refs/heads/release/2.4:refund.sh) == $(git_origin show "$main":refund.sh) ]] || fail 'The release does not contain the complete refund fix.'
