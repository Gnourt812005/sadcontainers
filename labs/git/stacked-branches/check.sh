#!/usr/bin/env bash
# SPOILER: require the three export changes directly above the reviewed parser.
set -uo pipefail
repo=/home/learner/ledger
origin=/srv/git/ledger.git
base=005194849867098141b9a52e5b7ce82511d5d9ea
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Main protects both the original teammate history and the review changes.
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
tip=$(git_origin rev-parse --verify refs/heads/feature/export) || fail 'Origin feature/export is missing.'
[[ $(git_repo rev-parse --verify refs/heads/feature/export) == "$tip" ]] || fail 'Local and origin feature/export differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The export branch does not build on the reviewed main.'

# Exact parent links exclude old parser commits and merges without pinning new IDs.
mapfile -t commits < <(git_origin rev-list --reverse "$base..$tip")
(( ${#commits[@]} == 3 )) || fail 'The export branch does not contain exactly your three commits above main.'
subjects=('Add CSV export' 'Add export header' 'Add export total')
parent=$base
for i in 0 1 2; do
  commit=${commits[$i]}
  [[ $(git_origin show -s --format=%P "$commit") == "$parent" ]] || fail 'The export commits are not a straight sequence above main.'
  [[ $(git_origin show -s --format='%an <%ae>|%s' "$commit") == "Sam Learner <sam@example.test>|${subjects[$i]}" ]] || fail 'The export commit subjects, order or authors have changed.'
  parent=$commit
done

# The shared parser and tests must survive unchanged, including their file modes.
git_origin diff --quiet "$base" "$tip" -- parser.sh test.sh || fail 'The reviewed parser or test script has changed.'
[[ $(git_origin ls-tree "$tip" -- export.sh) == '100755 blob '* ]] || fail 'The pushed export script is missing or not executable.'

# Run the unchanged tests against the pushed tree, including the real export program.
tmp=$(mktemp -d 2>/dev/null) || fail 'The pushed ledger could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The pushed ledger could not be inspected.'
(cd "$tmp" && bash ./test.sh </dev/null >/dev/null 2>&1) || fail 'The pushed ledger export does not pass its tests.'
