#!/usr/bin/env bash
# SPOILER: compare CI output with full clones at several future revisions.
set -uo pipefail
repo=/home/learner/agent
origin=/srv/git/agent.git
base=10ef5051b3339811249237fe1c3d305a0d43532f
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the published history, tag and version program.
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original main history is missing.'
[[ $(git_origin rev-parse refs/tags/v2.3.0) == 58063e1f0e751f7b4f4a3f1bc32a36593d380737 ]] || fail 'The original release tag has changed.'
git_origin diff --quiet "$base" "$tip" -- version.sh || fail 'The version program has changed.'

# A private copy lets the checker advance history without touching origin.
tmp=$(mktemp -d) || fail 'The published CI job could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp" || fail 'The published CI job could not be inspected.'
as_learner git clone --bare "$origin" "$tmp/origin.git" || fail 'The published CI job could not be inspected.'
as_learner git clone "$tmp/origin.git" "$tmp/work" || fail 'The published CI job could not be inspected.'
work="$tmp/work"
for stage in initial commit tag later; do
  case $stage in
    commit|later)
      printf '%s\n' "$stage" >> "$work/future.txt"
      as_learner git -C "$work" add future.txt || fail 'The future version could not be checked.'
      as_learner git -C "$work" -c user.name='CI Test' -c user.email=ci@example.test commit -m "Future $stage" >/dev/null || fail 'The future version could not be checked.'
      as_learner git -C "$work" push origin main >/dev/null || fail 'The future version could not be checked.' ;;
    tag) as_learner git -C "$work" tag v9.8.7 && as_learner git -C "$work" push origin v9.8.7 >/dev/null || fail 'The future version could not be checked.' ;;
  esac
  expected=$(as_learner "$work/version.sh") || fail 'The full clone version could not be checked.'
  actual=$(cd "$tmp" && CI_REPO_URL="file://$tmp/origin.git" as_learner "$work/ci/run.sh") || fail 'The published CI job did not report a version.'
  [[ $expected != unknown && $actual == "$expected" ]] || fail 'The published CI version does not match a full clone.'
done
