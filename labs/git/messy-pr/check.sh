#!/usr/bin/env bash
# SPOILER: inspect the published branch and the two reviewable changes.
set -uo pipefail
repo=/home/learner/reports
origin=/srv/git/reports.git
base=11b1916df04a384dc13be193f57555ce5f1da560
old=c31d0dd6cbd2deef44ed5cab6775df1ec1dac3c8
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }
# The player may or may not have updated their local main; origin's must not move.
[[ $(git_origin rev-parse refs/heads/main) == "$base" && ( $(git_repo rev-parse refs/heads/main) == "$old" || $(git_repo rev-parse refs/heads/main) == "$base" ) ]] || fail 'Main has changed.'
# The published branch must be the same two changes as the local branch.
tip=$(git_repo rev-parse refs/heads/feature/csv-export) || fail 'The local feature branch is missing.'
[[ $(git_origin rev-parse refs/heads/feature/csv-export) == "$tip" ]] || fail 'The published feature branch does not match the local branch.'
git_repo merge-base --is-ancestor "$base" "$tip" || fail 'The feature branch does not build on the latest main.'
mapfile -t commits < <(git_repo rev-list --reverse "$base..$tip")
[[ ${#commits[@]} == 2 && $(git_repo show -s --format=%P "${commits[0]}") == "$base" && $(git_repo show -s --format=%P "${commits[1]}") == "${commits[0]}" ]] || fail 'The feature branch does not contain exactly two commits.'
# Each change has a distinct review scope and a useful subject.
for i in 0 1; do
  subject=$(git_repo show -s --format=%s "${commits[$i]}")
  [[ -n $subject && ! ${subject,,} =~ ^(wip|fixup|tmp) ]] || fail 'A commit subject is not meaningful.'
  if [[ $i == 0 ]]; then dir=src; else dir=docs; fi
  files=$(git_repo diff-tree --no-commit-id --name-only -r "${commits[$i]}")
  [[ -n $files ]] || fail 'A required change is missing.'
  while IFS= read -r file; do [[ $file == "$dir"/* ]] || fail 'The two changes do not have the required scope.'; done <<< "$files"
done
# Tree IDs compare the delivered files and modes, independent of commit IDs.
[[ $(git_repo rev-parse "$tip:src") == 1ab2c110409cc91edd4fe0e41002212b608b1697 && $(git_repo rev-parse "$tip:docs") == cd2b89a6284906cdcffeef90e4995e1b4bdbbaeb ]] || fail 'The export or documentation contents have changed.'
