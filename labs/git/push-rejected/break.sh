#!/usr/bin/env bash
# SPOILER: create the project and its Git history.
set -euo pipefail
repo=/home/learner/runbooks
origin=/srv/git/runbooks.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Start the shared repository with a teammate-owned history.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'

# Build a small project before the scenario begins.
cat > "$repo/README.md" <<'S'
# Operations runbooks

Use these notes during service incidents.
S
commit '2026-03-01T09:00:00+0000' 'Document runbooks'
cat > "$repo/service.txt" <<'S'
Service incident

Start: check service status.

Recovery: restart after approval.
S
commit '2026-03-02T09:00:00+0000' 'Add service incident steps'
echo 'Escalate to the on-call engineer.' > "$repo/escalation.txt"
commit '2026-03-03T09:00:00+0000' 'Add escalation guidance'
git_repo push -u origin main >/dev/null 2>&1

# The player has two local changes that have not been published.
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
sed -i 's/Start: check service status./Start: check service status and recent alerts./' "$repo/service.txt"
commit '2026-03-04T09:00:00+0000' 'Include recent alerts'
echo 'Record the incident timeline.' >> "$repo/escalation.txt"
commit '2026-03-05T09:00:00+0000' 'Record incident timeline'

# The teammate publishes independently, leaving the player's remote-tracking ref stale.
tmp=$(mktemp -d /tmp/runbooks-teammate.XXXXXX)
chown learner:learner "$tmp"
as_learner git clone "$origin" "$tmp/repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
sed -i 's/Recovery: restart after approval./Recovery: restart after approval and verify health./' "$tmp/repo/service.txt"
as_learner git -C "$tmp/repo" add .
GIT_AUTHOR_DATE='2026-03-06T09:00:00+0000' GIT_COMMITTER_DATE='2026-03-06T09:00:00+0000' as_learner git -C "$tmp/repo" commit -m 'Verify service recovery' >/dev/null
echo 'Notify the service owner.' > "$tmp/repo/contacts.txt"
as_learner git -C "$tmp/repo" add .
GIT_AUTHOR_DATE='2026-03-07T09:00:00+0000' GIT_COMMITTER_DATE='2026-03-07T09:00:00+0000' as_learner git -C "$tmp/repo" commit -m 'Notify service owner' >/dev/null
as_learner git -C "$tmp/repo" push origin main >/dev/null 2>&1
rm -rf "$tmp"
