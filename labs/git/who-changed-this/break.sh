#!/usr/bin/env bash
# SPOILER: create the project and its history.
set -euo pipefail
repo=/home/learner/scheduler
origin=/srv/git/scheduler.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Seed shared history with distinct teammates and fixed dates.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Scheduler

The scheduler launches recurring jobs using `scheduler.conf` and `jobs.conf`.
Durations are in seconds unless a field says otherwise.
S
commit '2026-01-10T09:00:00+0000' 'Describe scheduler configuration'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
cat > "$repo/scheduler.conf" <<'S'
# Dispatcher settings
request_timeout=30
connect_timeout=10
poll_interval=60
max_workers=4
retry_delay=20
max_retries=3
queue_limit=100
log_level=info
history_days=7
shutdown_grace=15
health_interval=30
S
commit '2026-01-11T09:00:00+0000' 'Configure the dispatcher'
export GIT_AUTHOR_NAME='Nora Diaz' GIT_AUTHOR_EMAIL='nora@example.test'
export GIT_COMMITTER_NAME='Nora Diaz' GIT_COMMITTER_EMAIL='nora@example.test'
cat > "$repo/jobs.conf" <<'S'
# job interval_seconds
cleanup 3600
reports 900
S
commit '2026-01-12T09:00:00+0000' 'Schedule maintenance jobs'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Teammates work in a separate clone; vary where their settings change lands.
peer=/tmp/scheduler-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
repo=$peer
position=$((4 + RANDOM % 16))
subjects=(
  'Poll the queue more often' 'Document the cleanup job' 'Increase worker capacity'
  'Schedule inventory refresh' 'Keep job history longer' 'Document report cadence'
  'Add a metrics collection job' 'Slow retries during outages' 'Raise the queue limit'
  'Document dispatcher health checks' 'Schedule database snapshots' 'Allow longer shutdowns'
  'Increase connection timeout' 'Document job intervals' 'Add an audit export job'
  'Reduce the health check interval' 'Schedule stale session cleanup' 'Clarify configuration units'
  'Retry transient failures once more' 'Add a billing reconciliation job' 'Document worker capacity'
)
for i in $(seq 1 21); do
  case $((i % 4)) in
    0) name='Maya Chen'; email='maya@example.test' ;;
    1) name='Ravi Shah'; email='ravi@example.test' ;;
    2) name='Nora Diaz'; email='nora@example.test' ;;
    3) name='Omar Reed'; email='omar@example.test' ;;
  esac
  export GIT_AUTHOR_NAME="$name" GIT_AUTHOR_EMAIL="$email" GIT_COMMITTER_NAME="$name" GIT_COMMITTER_EMAIL="$email"
  case $i in
    1) sed -i 's/poll_interval=60/poll_interval=45/' "$repo/scheduler.conf" ;;
    2) echo 'Cleanup removes expired job records.' >> "$repo/README.md" ;;
    3) sed -i 's/max_workers=4/max_workers=6/' "$repo/scheduler.conf" ;;
    4) echo 'inventory 1800' >> "$repo/jobs.conf" ;;
    5) sed -i 's/history_days=7/history_days=14/' "$repo/scheduler.conf" ;;
    6) echo 'Reports run every 15 minutes.' >> "$repo/README.md" ;;
    7) echo 'metrics 300' >> "$repo/jobs.conf" ;;
    8) sed -i 's/retry_delay=20/retry_delay=30/' "$repo/scheduler.conf" ;;
    9) sed -i 's/queue_limit=100/queue_limit=200/' "$repo/scheduler.conf" ;;
    10) echo 'The dispatcher exposes a periodic health check.' >> "$repo/README.md" ;;
    11) echo 'snapshot 86400' >> "$repo/jobs.conf" ;;
    12) sed -i 's/shutdown_grace=15/shutdown_grace=25/' "$repo/scheduler.conf" ;;
    13) sed -i 's/connect_timeout=10/connect_timeout=15/' "$repo/scheduler.conf" ;;
    14) echo 'Job intervals are expressed in seconds.' >> "$repo/README.md" ;;
    15) echo 'audit_export 7200' >> "$repo/jobs.conf" ;;
    16) sed -i 's/health_interval=30/health_interval=20/' "$repo/scheduler.conf" ;;
    17) echo 'session_cleanup 3600' >> "$repo/jobs.conf" ;;
    18) echo 'History retention is expressed in days.' >> "$repo/README.md" ;;
    19) sed -i 's/max_retries=3/max_retries=4/' "$repo/scheduler.conf" ;;
    20) echo 'billing_reconcile 86400' >> "$repo/jobs.conf" ;;
    21) echo 'Worker capacity limits concurrent jobs.' >> "$repo/README.md" ;;
  esac
  commit "2026-03-$(printf '%02d' "$i")T09:00:00+0000" "${subjects[$((i-1))]}"
  if (( i == position )); then
    # This operational change includes the transition the player must identify.
    sed -i -e 's/request_timeout=30/request_timeout=5/' -e 's/log_level=info/log_level=notice/' "$repo/scheduler.conf"
    commit "2026-03-$(printf '%02d' "$i")T12:00:00+0000" 'Adjust dispatcher defaults'
  fi
done

# A later formatting change touches every setting.
sed -i 's/^/  /' "$repo/scheduler.conf"
commit '2026-04-01T09:00:00+0000' 'Align configuration formatting'
git_repo push origin main >/dev/null 2>&1
repo=/home/learner/scheduler
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo pull --ff-only >/dev/null 2>&1

# Keep the original branch tip for integrity checks, not the answer.
git_repo rev-parse main > /srv/git/scheduler.tip
