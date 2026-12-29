#!/usr/bin/env bash
# SPOILER: inspect the requested result without changing the repositories.
set -uo pipefail
repo=/home/learner/notifier
origin=/srv/git/notifier.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# The team history is immutable and both feature references must agree.
base=a671b44fa2c4df9d49a005a036199162c42655f8
[[ $(git_origin rev-parse refs/heads/main) == "$base" ]] || fail 'Origin main has changed.'
tip=$(git_origin rev-parse refs/heads/feature/sms) || fail 'The shared SMS branch is missing.'
[[ $(git_repo rev-parse refs/heads/feature/sms) == "$tip" ]] || fail 'The local and shared SMS branches differ.'

# Each of the four original changes must be a single-parent commit in order.
mapfile -t commits < <(git_origin rev-list --reverse "$base..$tip")
(( ${#commits[@]} == 4 )) || fail 'The SMS history does not contain the four requested commits.'
subjects=('Enable SMS delivery' 'Set SMS sender' 'Increase retry limit' 'Set SMS region')
parent=$base
for i in 0 1 2 3; do
  [[ $(git_origin show -s --format=%P "${commits[$i]}") == "$parent" ]] || fail 'The SMS history is not linear on main.'
  [[ $(git_origin show -s --format='%an <%ae>|%s' "${commits[$i]}") == "Sam Learner <sam@example.test>|${subjects[$i]}" ]] || fail 'The SMS commits are incomplete or out of order.'
  parent=${commits[$i]}
done

# Validate all requested settings and the shared validator on the pushed tree.
git_origin diff --quiet "$base" "$tip" -- check-config.sh || fail 'The shared configuration validator has changed.'
config=$(git_origin show "$tip:notify.conf") || fail 'The shared notification settings are missing.'
for line in 'retry_limit=5 retry_delay=30' 'queue_workers=4' 'sms_enabled=yes' 'sms_sender=service' 'sms_region=west' 'mail_enabled=yes' 'mail_sender=alerts@example.test' 'queue_name=alerts' 'queue_batch=50' 'log_level=info' 'log_target=stdout'; do
  [[ $(printf '%s\n' "$config" | grep -Fxc "$line") == 1 ]] || fail 'The shared notification settings are incomplete.'
done
[[ $config != *'<<<<<<<'* && $config != *'======='* && $config != *'>>>>>>>'* ]] || fail 'The shared notification settings contain conflict markers.'
tmp=$(mktemp -d) || fail 'The shared project could not be inspected.'
trap 'rm -rf "$tmp"' EXIT
git_origin archive "$tip" | tar -x -C "$tmp" 2>/dev/null || fail 'The shared project could not be inspected.'
(cd "$tmp" && bash ./check-config.sh </dev/null >/dev/null 2>&1) || fail 'The shared notification settings do not pass validation.'
