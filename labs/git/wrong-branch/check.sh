#!/usr/bin/env bash
# SPOILER: check both histories and the unfinished edit without changing the clone.
set -uo pipefail
repo=/home/learner/pricing-api
origin=/srv/git/pricing-api.git
base=49dcbd73907b3cc4fe032c6022ce79f87651888b
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# The original object identifies main even if someone rewrites the same subjects.
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
[[ $(git_repo rev-parse refs/heads/main) == "$base" ]] || fail 'Local main does not match the original main.'

# Trees capture each complete change while allowing rewritten commit IDs.
feature_ok() {
  local gitcmd=$1 tip=$2 parent=$base commit i
  local -a commits
  local -a subjects=('Define bulk discount rules' 'Apply bulk discounts' 'Document bulk discounts')
  local -a trees=(46f6083ce9f0c9c1b1eca33d2a927106694c19a9 5911f7cbb460a9393830ed2b1746940fc72725c3 ec6ccba077dd0ba77691e7d9a63801e54a407c2c)
  "$gitcmd" merge-base --is-ancestor "$base" "$tip" || return 1
  mapfile -t commits < <("$gitcmd" rev-list --reverse "$base..$tip")
  (( ${#commits[@]} >= 3 )) || return 1
  for i in 0 1 2; do
    commit=${commits[$i]}
    [[ $("$gitcmd" show -s --format=%P "$commit") == "$parent" ]] || return 1
    [[ $("$gitcmd" show -s --format='%an <%ae>|%s' "$commit") == "Sam Learner <sam@example.test>|${subjects[$i]}" ]] || return 1
    [[ $("$gitcmd" rev-parse "$commit^{tree}") == "${trees[$i]}" ]] || return 1
    parent=$commit
  done
  # Later work must leave the delivered rules and calculation intact.
  [[ -z $("$gitcmd" diff --name-only "$parent" "$tip" -- prices.conf price.sh) ]] || return 1
  "$gitcmd" show "$tip:README.md" | grep -Fx 'Orders of at least 10 items receive a 15% bulk discount.' >/dev/null
}
feature_ok git_repo refs/heads/feature/bulk-discount || fail 'The local feature branch does not contain the completed work.'
feature_ok git_origin refs/heads/feature/bulk-discount || fail 'The origin feature branch does not contain the completed work.'

# A stashed edit is not available in either requested location.
if ! grep -Fxq 'Review: round totals before invoicing.' "$repo/README.md" 2>/dev/null && \
   ! git_repo show refs/heads/feature/bulk-discount:README.md | grep -Fx 'Review: round totals before invoicing.' >/dev/null; then
  fail 'The unfinished edit is missing from the working tree and local feature branch; a stash alone is not enough.'
fi
