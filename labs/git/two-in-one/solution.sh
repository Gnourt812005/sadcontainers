#!/usr/bin/env bash
# SPOILER: split the settings into two independent branches.
set -euo pipefail
repo=/home/learner/portal
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Replay each feature and stage only its part of the final change.
git_repo switch -c feature/dark-mode main >/dev/null
git_repo cherry-pick feature/profile~4 feature/profile~2 >/dev/null
git_repo diff -U0 feature/profile^ feature/profile -- dark.css settings.conf > /tmp/portal-dark.patch
git_repo apply --unidiff-zero /tmp/portal-dark.patch
rm -f /tmp/portal-dark.patch
git_repo add dark.css
printf 'y\nn\n' | runuser -u learner -- git -C "$repo" add -p settings.conf >/dev/null
git_repo commit -m 'Polish dark display' >/dev/null
git_repo restore settings.conf
git_repo push origin feature/dark-mode >/dev/null 2>&1
git_repo switch -c feature/avatars main >/dev/null
git_repo cherry-pick feature/profile~3 feature/profile~1 >/dev/null
git_repo diff -U0 feature/profile^ feature/profile -- avatar.sh settings.conf > /tmp/portal-avatar.patch
git_repo apply --unidiff-zero /tmp/portal-avatar.patch
rm -f /tmp/portal-avatar.patch
git_repo add avatar.sh
printf 'n\ny\n' | runuser -u learner -- git -C "$repo" add -p settings.conf >/dev/null
git_repo commit -m 'Polish profile avatars' >/dev/null
git_repo restore settings.conf
git_repo push origin feature/avatars >/dev/null 2>&1
