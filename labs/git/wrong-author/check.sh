#!/usr/bin/env bash
# SPOILER: inspect the requested outcome without changing the clone.
set -uo pipefail
repo=/home/learner/timesheet
origin=/srv/git/timesheet.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the original shared history and exact series of changes.
base=19bd232ba4085185c2f616ce07ce99f36af9f985
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The shared history is missing.'
mapfile -t commits < <(git_origin rev-list --reverse "$base..$tip")
[[ ${#commits[@]} == 4 ]] || fail 'The four timesheet changes are incomplete.'
subjects=('Record rounding policy' 'Explain recorded hours' 'Require manager approval' 'Document submission')
trees=(cf295ca18129618f5778644cb180c4443d975731 b26c52c61fc7b8c671a42124f1000c818a0f8eff 60f7d34289b00c7b9890273f30016e92d04bac3f 971e53016f16c3b4d72cb30efc27ce180d4290fc)
parent=$base
for i in 0 1 2 3; do
  c=${commits[$i]}
  [[ $(git_origin show -s --format=%P "$c") == "$parent" && $(git_origin show -s --format=%s "$c") == "${subjects[$i]}" && $(git_origin rev-parse "$c^{tree}") == "${trees[$i]}" ]] || fail 'The timesheet changes are incomplete or out of order.'
  author='Sam Learner <sam@example.test>'
  [[ $i == 2 ]] && author='Maya Chen <maya@example.test>'
  [[ $(git_origin show -s --format='%an <%ae>' "$c") == "$author" ]] || fail 'The timesheet authorship is incorrect.'
  fields=$(git_origin show -s --format='%an <%ae>|%cn <%ce>' "$c")
  [[ $fields != *sammy* && $fields != *sam.home@example.test* ]] || fail 'A personal identity remains in the published commits.'
  parent=$c
done

# Git's effective identity governs the next commit in this clone.
[[ $(git_repo var GIT_AUTHOR_IDENT) == 'Sam Learner <sam@example.test>'* && $(git_repo var GIT_COMMITTER_IDENT) == 'Sam Learner <sam@example.test>'* ]] || fail 'Future commits do not use your work identity.'
