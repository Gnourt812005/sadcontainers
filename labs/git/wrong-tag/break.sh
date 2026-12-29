#!/usr/bin/env bash
# SPOILER: construct the project and its history.
set -euo pipefail
repo=/home/learner/exporter
origin=/srv/git/exporter.git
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
# Exporter

Run `./export.sh` to print the export settings and version.
S
commit '2026-04-01T09:00:00+0000' 'Document exporter'
cat > "$repo/export.conf" <<'S'
format=csv
destination=archive
region=west
compression=none
include_headers=yes
batch_size=100
retry_limit=3
timeout_seconds=30
owner=operations
schedule=daily
encoding=utf8
log_level=info
S
commit '2026-04-02T09:00:00+0000' 'Set export defaults'
cat > "$repo/export.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./export.conf
printf 'Exporter %s: %s to %s\n' "$(cat VERSION)" "$format" "$destination"
S
chmod +x "$repo/export.sh"
echo 3.1.0 > "$repo/VERSION"
commit '2026-04-03T09:00:00+0000' 'Add versioned export command'
GIT_COMMITTER_DATE='2026-04-03T10:00:00+0000' git_repo tag -a v3.1.0 -m 'Release 3.1.0'
sed -i 's/batch_size=100/batch_size=200/' "$repo/export.conf"
commit '2026-04-04T09:00:00+0000' 'Increase export batch size'
echo 3.2.0 > "$repo/VERSION"
commit '2026-04-05T09:00:00+0000' 'Release version 3.2.0'
sed -i 's/log_level=info/log_level=debug/' "$repo/export.conf"
commit '2026-04-06T09:00:00+0000' 'Prepare export diagnostics'

# The published release label accidentally names the older version.
GIT_COMMITTER_DATE='2026-04-06T10:00:00+0000' git_repo tag -a v3.2.0 -m 'Release 3.2.0' v3.1.0^{}
git_repo push -u origin main --tags >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
