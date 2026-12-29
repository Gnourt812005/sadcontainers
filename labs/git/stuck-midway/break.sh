#!/usr/bin/env bash
# SPOILER: construct the project and its history.
set -euo pipefail
repo=/home/learner/deploy-notes
origin=/srv/git/deploy-notes.git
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
# Deploy notes

Run `./deploy.sh` to print the deployment plan.
S
commit '2026-02-01T09:00:00+0000' 'Document deployment plan'
cat > "$repo/deploy.conf" <<'S'
service=orders
environment=staging
strategy=rolling
replicas=3
health_path=/health
health_timeout=10
batch_size=1
pause_seconds=5
rollback=manual
region=west
log_level=info
artifact_store=primary
verify_health=yes
traffic_shift=gradual
audit=enabled
release_window=daytime
notify=operations
S
commit '2026-02-02T09:00:00+0000' 'Configure deployment defaults'
cat > "$repo/deploy.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./deploy.conf
printf 'Deploy %s to %s with %s replicas\n' "$service" "$environment" "$replicas"
S
chmod +x "$repo/deploy.sh"
commit '2026-02-03T09:00:00+0000' 'Print deployment plan'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The learner's feature has two changes, the second overlapping main.
git_repo switch -c feature/rollback >/dev/null
sed -i 's/notify=operations/notify=release-team/' "$repo/deploy.conf"
commit '2026-02-04T09:00:00+0000' 'Notify the release team'
sed -i 's/rollback=manual/rollback=automatic/' "$repo/deploy.conf"
commit '2026-02-05T09:00:00+0000' 'Enable automatic rollback'
git_repo push -u origin feature/rollback >/dev/null 2>&1

# A teammate advances main independently before the interrupted replay.
peer=/tmp/deploy-notes-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Iris Park' GIT_AUTHOR_EMAIL='iris@example.test'
export GIT_COMMITTER_NAME='Iris Park' GIT_COMMITTER_EMAIL='iris@example.test'
sed -i 's/rollback=manual/rollback=assisted/' "$peer/deploy.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-06T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-06T09:00:00+0000' as_learner git -C "$peer" commit -m 'Use assisted rollback' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo fetch origin >/dev/null 2>&1
git_repo branch -f main origin/main
printf '%s\n' 'Ask operations to review the rollback plan.' > "$repo/todo.txt"
chown learner:learner "$repo/todo.txt"

# Stop after one replayed commit, at the conflicting rollback setting.
GIT_COMMITTER_DATE='2026-02-07T09:00:00+0000' git_repo rebase main >/dev/null 2>&1 || :
