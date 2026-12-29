#!/usr/bin/env bash
# SPOILER: check the requested outcome.
set -uo pipefail
repo=/home/learner/checkout
origin=/srv/git/checkout.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Protect the original shared history.
base=7e4e3f83b301ae0faac4f808a75f1e1bef21bf91
feature=ade9820036da870c212b6c1789754ed2e2ec151f
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local and origin main differ.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'The shared main history is missing.'
[[ $(git_origin rev-parse refs/heads/feature/express-pay) == "$feature" ]] || fail 'The feature branch has changed.'

# The complete files retain the original project and both later edits.
[[ $(git_origin show "$tip:checkout.conf") == "$(cat <<'S'
# Checkout configuration

# Payment
currency=USD
payment=standard

# Basket
basket_limit=40
tax_mode=standard
shipping=standard

# Display
locale=en_US
receipt=email

# Operations
region=west
S
)" ]] || fail 'Checkout settings do not contain the required changes.'
[[ $(git_origin show "$tip:README.md") == "$(cat <<'S'
# Checkout

## Payment

Orders use the standard payment flow.

## Basket

A basket can hold up to 40 items.

## Receipts

Receipts are sent by email.

## Support

Support: support@example.test
S
)" ]] || fail 'The checkout documentation does not contain the required changes.'
git_origin diff --quiet "$base" "$tip" -- smoke.sh || fail 'The smoke test has changed.'

# Run the test from the pushed tree.
tmp=$(mktemp -d) || fail 'The pushed project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The pushed project could not be inspected.'
(cd "$tmp" && bash ./smoke.sh </dev/null >/dev/null 2>&1) || fail 'The checkout smoke test does not pass.'
