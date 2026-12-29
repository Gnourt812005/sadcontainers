#!/usr/bin/env bash
# SPOILER: create the scenario.
set -euo pipefail
repo=/home/learner/inventory
origin=/srv/git/inventory.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Start with a shared project and dated teammate history.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
printf '# inventory\n\nRun ./app.sh COUNT to assess stock.\n' > "$repo/README.md"
commit '2026-02-01T09:00:00+0000' 'Document the project'
cat > "$repo/settings.conf" <<'S'
# Stock display
warehouse=north
currency=USD
unit=items
sort=name

# Reorder policy
threshold=10
review=daily
alerts=on

# Receiving
receiving=manual
batch=small
S
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
commit '2026-02-02T09:00:00+0000' 'Set default preferences'
cat > "$repo/app.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./settings.conf
count=${1:-}
if [[ ! $count =~ ^[0-9]+$ ]]; then
  echo 'Provide a nonnegative stock count.' >&2
  exit 1
fi
if (( count < threshold )); then
  printf '%s: reorder %s (%s review, %s alerts)\n' "$warehouse" "$unit" "$review" "$alerts"
else
  printf '%s: stock is sufficient (%s %s)\n' "$warehouse" "$count" "$unit"
fi
S
chmod +x "$repo/app.sh"
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
commit '2026-02-03T09:00:00+0000' 'Assess available stock'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The shared branch advances while the learner is working.
git_repo switch -c develop >/dev/null
sed -i 's/threshold=10/threshold=12/' "$repo/settings.conf"
commit '2026-04-01T09:00:00+0000' 'Raise reorder threshold'
git_repo push -u origin develop >/dev/null 2>&1
peer=/tmp/inventory-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
as_learner git -C "$peer" switch develop >/dev/null
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
sed -i 's/review=daily/review=hourly/' "$peer/settings.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-04-02T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-02T09:00:00+0000' as_learner git -C "$peer" commit -m 'Review stock hourly' >/dev/null
sed -i 's/alerts=on/alerts=email/' "$peer/settings.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-04-03T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-03T09:00:00+0000' as_learner git -C "$peer" commit -m 'Send stock alerts by email' >/dev/null
as_learner git -C "$peer" push origin develop >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo fetch origin >/dev/null 2>&1
git_repo merge --ff-only origin/develop~1 >/dev/null

# Ravi publishes a replacement history from the common starting point.
as_learner git -C "$peer" reset --hard origin/main >/dev/null
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
sed -i 's/warehouse=north/warehouse=central/' "$peer/settings.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-04-04T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-04T09:00:00+0000' as_learner git -C "$peer" commit -m 'Move to central warehouse' >/dev/null
sed -i 's/batch=small/batch=large/' "$peer/settings.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-04-05T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-05T09:00:00+0000' as_learner git -C "$peer" commit -m 'Receive larger batches' >/dev/null
as_learner git -C "$peer" push --force origin develop >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo fetch origin >/dev/null 2>&1
