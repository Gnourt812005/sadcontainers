#!/usr/bin/env bash
# SPOILER: require the published teammate history and both sets of changes.
set -uo pipefail
repo=/home/learner/runbooks
origin=/srv/git/runbooks.git
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# Preserve the teammate history and publish the same tip locally and remotely.
teammate=c802f19f481fe37bf57653dd54f966229f14bd45
tip=$(git_origin rev-parse refs/heads/main)
git_origin merge-base --is-ancestor "$teammate" "$tip" || fail 'The teammate changes are missing from origin main.'
[[ $(git_repo rev-parse refs/heads/main) == "$tip" ]] || fail 'Local main does not match origin main.'

# Both player commits and the resulting content must survive integration.
for subject in 'Include recent alerts' 'Record incident timeline'; do
  git_origin log "$tip" --format='%an <%ae>|%s' | grep -Fx "Sam Learner <sam@example.test>|$subject" >/dev/null || fail 'Your runbook commits are missing from origin main.'
done
service=$(git_origin show "$tip":service.txt)
escalation=$(git_origin show "$tip":escalation.txt)
[[ $service == *'Start: check service status and recent alerts.'* && $service == *'Recovery: restart after approval and verify health.'* && $escalation == *'Record the incident timeline.'* && $(git_origin show "$tip":contacts.txt) == 'Notify the service owner.' ]] || fail 'The published runbooks are missing changes.'
