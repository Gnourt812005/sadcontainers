#!/usr/bin/env bash
# SPOILER: protect unfinished work while publishing the small correction.
set -euo pipefail
repo=/home/learner/storefront
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_repo stash push -u >/dev/null
git_repo switch main >/dev/null
sed -i 's/old@shop.example.test/help@shop.example.test/' "$repo/config/site.env"
git_repo add config/site.env
git_repo commit -m 'Correct support address' >/dev/null
git_repo push origin main >/dev/null 2>&1
git_repo switch feature/search >/dev/null
git_repo stash pop >/dev/null
