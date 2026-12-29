#!/usr/bin/env bash
# SPOILER: inspect both reachable local history and every object in origin.
set -uo pipefail
repo=/home/learner/billing
origin=/srv/git/billing.git
base=eacceb7706001b4b1f7e3b2a4200a0bb9853a61e
key='lab-key-copper-8472'
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }
# The published work must retain the original shared history and settings.
tip=$(git_origin rev-parse refs/heads/main) || fail 'Origin main is missing.'
git_origin merge-base --is-ancestor "$base" "$tip" || fail 'Origin main does not preserve the original history.'
for subject in 'Set billing currency' 'Set payment terms' 'Add billing contact'; do
  git_origin log --format=%s "$base..$tip" | grep -Fx "$subject" >/dev/null || fail 'The published history is missing billing work.'
done
[[ $(git_origin show "$tip:currency.conf") == 'currency=USD' && $(git_origin show "$tip:terms.conf") == 'net_days=30' && $(git_origin show "$tip:contact.conf") == 'email=accounts@example.test' ]] || fail 'The published billing settings are incomplete.'
[[ $(git_origin show "$tip:config/payments.env") == $'PAYMENT_MODE=test\nPAYMENT_TIMEOUT=30\nPAYMENT_KEY=' ]] || fail 'The published payment settings are incomplete.'
# Batch mode deliberately reads an object list, never the enclosing script.
if runuser -u learner -- git --git-dir="$origin" cat-file --batch-all-objects --batch </dev/null 2>/dev/null | grep -aF "$key" >/dev/null; then fail 'Origin still contains the old key.'; fi
if git_repo rev-list --objects --branches --glob=refs/stash | cut -d' ' -f1 | runuser -u learner -- git -C "$repo" cat-file --batch 2>/dev/null | grep -aF "$key" >/dev/null; then fail 'Local branch or stash history still contains the old key.'; fi
