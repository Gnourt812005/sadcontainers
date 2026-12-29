#!/usr/bin/env bash
# SPOILER: construct the project and its history.
set -euo pipefail
repo=/home/learner/notifier
origin=/srv/git/notifier.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Start the shared project with a teammate's dated history.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Nora Wells' GIT_AUTHOR_EMAIL='nora@example.test'
export GIT_COMMITTER_NAME='Nora Wells' GIT_COMMITTER_EMAIL='nora@example.test'
cat > "$repo/README.md" <<'S'
# Notifier

Run `./check-config.sh` to validate delivery settings.
S
commit '2026-05-01T09:00:00+0000' 'Document notifier'
cat > "$repo/notify.conf" <<'S'
# Delivery defaults
retry_limit=3 retry_delay=10

# Mail delivery
mail_enabled=yes
mail_sender=alerts@example.test

# Queue processing
queue_name=alerts
queue_workers=2
queue_batch=50

# Logging
log_level=info
log_target=stdout

# SMS delivery
sms_enabled=no
sms_sender=alerts
S
commit '2026-05-02T09:00:00+0000' 'Configure notification delivery'
cat > "$repo/check-config.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if ! grep -Eq '^retry_limit=[0-9]+ retry_delay=[0-9]+$' notify.conf; then
  echo 'Retry settings are invalid.' >&2
  exit 1
fi
if ! grep -Eq '^sms_enabled=(yes|no)$' notify.conf; then
  echo 'SMS setting is invalid.' >&2
  exit 1
fi
echo 'Notification settings are valid.'
S
chmod +x "$repo/check-config.sh"
commit '2026-05-03T09:00:00+0000' 'Validate notification settings'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The learner starts the feature before another shared change.
git_repo switch -c feature/sms >/dev/null
sed -i 's/sms_enabled=no/sms_enabled=yes/' "$repo/notify.conf"
commit '2026-05-04T09:00:00+0000' 'Enable SMS delivery'
sed -i 's/sms_sender=alerts/sms_sender=service/' "$repo/notify.conf"
commit '2026-05-05T09:00:00+0000' 'Set SMS sender'

# A teammate's earlier main update was merged into the feature.
peer=/tmp/notifier-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Omar Diaz' GIT_AUTHOR_EMAIL='omar@example.test'
export GIT_COMMITTER_NAME='Omar Diaz' GIT_COMMITTER_EMAIL='omar@example.test'
sed -i 's/queue_workers=2/queue_workers=4/' "$peer/notify.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-05-06T09:00:00+0000' GIT_COMMITTER_DATE='2026-05-06T09:00:00+0000' as_learner git -C "$peer" commit -m 'Increase queue workers' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo fetch origin >/dev/null 2>&1
GIT_COMMITTER_DATE='2026-05-07T09:00:00+0000' git_repo merge --no-edit origin/main >/dev/null 2>&1
sed -i 's/retry_limit=3 retry_delay=10/retry_limit=5 retry_delay=10/' "$repo/notify.conf"
commit '2026-05-08T09:00:00+0000' 'Increase retry limit'
echo 'sms_region=west' >> "$repo/notify.conf"
commit '2026-05-09T09:00:00+0000' 'Set SMS region'
git_repo push -u origin feature/sms >/dev/null 2>&1

# The newer main change conflicts only with the feature retry line.
export GIT_AUTHOR_NAME='Omar Diaz' GIT_AUTHOR_EMAIL='omar@example.test'
export GIT_COMMITTER_NAME='Omar Diaz' GIT_COMMITTER_EMAIL='omar@example.test'
sed -i 's/retry_delay=10/retry_delay=30/' "$peer/notify.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-05-20T09:00:00+0000' GIT_COMMITTER_DATE='2026-05-20T09:00:00+0000' as_learner git -C "$peer" commit -m 'Increase retry delay' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
