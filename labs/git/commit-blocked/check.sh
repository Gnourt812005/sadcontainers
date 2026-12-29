#!/usr/bin/env bash
# SPOILER: verify the shared project and the team policies.
set -uo pipefail
repo=/home/learner/webshop
origin=/srv/git/webshop.git
base=5c31db322cce946040d63575bcffe4cb3251a503
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the shared history, local configuration and team checks.
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
[[ $(git_repo config --local --get core.hooksPath) == .githooks ]] || fail 'The team check configuration has changed.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The original main history is missing.'
git_origin diff --quiet "$base" "$tip" -- . ':(exclude)config/shipping.conf' || fail 'Other project files or team checks have changed.'

# Require the complete intended configuration and valid subjects for all new commits.
tmp=$(mktemp -d) || fail 'The published project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin show "$base:config/shipping.conf" | sed '/^service=express$/d; s/^free_over_cents=5000$/free_over_cents=4500/' > "$tmp/expected"
git_origin show "$tip:config/shipping.conf" > "$tmp/actual" || fail 'The shipping configuration is missing.'
# Blank lines don't matter: removing the extra key may or may not leave one behind.
sed -i '/^[[:space:]]*$/d' "$tmp/expected" "$tmp/actual"
cmp -s "$tmp/expected" "$tmp/actual" || fail 'The published shipping configuration is incomplete.'
git_origin log --format=%s "$base..$tip" > "$tmp/subjects" || fail 'The new commit subjects could not be inspected.'
[[ -s "$tmp/subjects" ]] || fail 'The requested change has not been published.'
if grep -Ev '^SHOP-[0-9]+: .+' "$tmp/subjects" >/dev/null; then fail 'A new commit subject does not follow the team policy.'; fi

# Execute the unchanged checks against the published tree.
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The published project could not be inspected.'
(cd "$tmp" && bash .githooks/pre-commit </dev/null >/dev/null 2>&1) || fail 'The published project does not pass the team checks.'
