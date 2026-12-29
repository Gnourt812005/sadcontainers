#!/usr/bin/env bash
# SPOILER: inspect the published content and fresh clone behavior.
set -uo pipefail
repo=/home/learner/pricelist
origin=/srv/git/pricelist.git
base=4b8ed560910eeca960522aa083fa6b2e54698ede
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Keep the original shared history and synchronize the feature branch.
tip=$(git_origin rev-parse refs/heads/feature/tax-rate) || fail 'The shared feature branch is missing.'
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
[[ $(git_repo rev-parse refs/heads/feature/tax-rate) == "$tip" ]] || fail 'Local and origin feature branches differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original main history is missing.'

# Compare the catalog with the intended single change.
tmp=$(mktemp -d) || fail 'The published project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp"
git_origin show "$base:catalog.csv" | sed 's/^standard,1900,5$/standard,1900,8/' > "$tmp/expected"
git_origin show "$tip:catalog.csv" > "$tmp/actual" || fail 'The published catalog is missing.'
cmp -s "$tmp/expected" "$tmp/actual" || fail 'The published catalog does not contain only the intended change.'
git_origin diff --quiet "$base" "$tip" -- . ':(exclude)catalog.csv' ':(exclude).gitattributes' ':(exclude)tools/import.bat' || fail 'Other project files have changed.'

# A fresh clone must enforce storage and checkout behavior independently of local config.
as_learner git clone -b feature/tax-rate "$origin" "$tmp/clone" >/dev/null || fail 'The published project could not be inspected.'
sed 's/$/\r/' "$tmp/clone/catalog.csv" > "$tmp/crlf" || fail 'The catalog storage behavior is incorrect.'
mv "$tmp/crlf" "$tmp/clone/catalog.csv" || fail 'The catalog storage behavior is incorrect.'
chown learner:learner "$tmp/clone/catalog.csv" 2>/dev/null || fail 'The catalog storage behavior is incorrect.'
as_learner git -C "$tmp/clone" add catalog.csv || fail 'The catalog storage behavior is incorrect.'
as_learner git -C "$tmp/clone" show :catalog.csv > "$tmp/staged" || fail 'The catalog storage behavior is incorrect.'
if LC_ALL=C grep $'\r' "$tmp/staged" >/dev/null; then fail 'The catalog is not stored with LF line endings.'; fi
[[ -f $tmp/clone/tools/import.bat ]] || fail 'The Windows import file is missing.'
# How it is stored is free (a rule may normalize it); what a checkout gets is not.
git_origin show "$base:tools/import.bat" > "$tmp/bat"
cmp -s "$tmp/bat" "$tmp/clone/tools/import.bat" || fail 'The Windows import file does not have CRLF line endings.'
