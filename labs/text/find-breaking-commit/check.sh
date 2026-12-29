#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Judges the answer by running the tests on that commit and its parent (no bisect here),
# so any correct commit passes, not just one specific hash.
set -uo pipefail
export GOCACHE=/var/cache/go-build GOTOOLCHAIN=local

repo=/home/learner/wordstats
ans_file=/home/learner/answer.txt
# The repo belongs to learner; safe.directory lets root read it without changing it.
git() { command git -c safe.directory='*' -C "$repo" "$@"; }

[[ -f $ans_file ]] || { echo "no answer yet: write the hash to $ans_file"; exit 1; }
ans=$(tr -d '[:space:]' < "$ans_file")
[[ $ans =~ ^[0-9a-f]{40}$ ]] || { echo "the answer must be one full 40-character commit hash"; exit 1; }
git cat-file -e "$ans^{commit}" 2>/dev/null || { echo "that hash is not a commit in this repo"; exit 1; }
parent=$(git rev-parse -q --verify "$ans^") || { echo "that is the first commit: there is nothing before it to compare"; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Extract one commit into its own directory and run go test there with the given flags.
# The learner's checkout is never touched. Returns go test's exit status.
run_at() {
  local c=$1; shift
  local dir=$work/$c
  mkdir -p "$dir"
  git archive "$c" | tar -x -C "$dir"
  (cd "$dir" && go test -count=1 "$@" ./... >/dev/null 2>&1)
}

# 1. The answer must build. A build error is not the regression we are looking for.
run_at "$ans" -run '^$' || { echo "$ans does not compile: a build error is not a test failure"; exit 1; }
# 2. The answer's tests must fail...
if run_at "$ans"; then echo "the tests still pass at $ans"; exit 1; fi
# 3. ...and the commit before it must pass.
run_at "$parent" || { echo "the tests already fail at the parent of $ans: it is not the first failing commit"; exit 1; }
