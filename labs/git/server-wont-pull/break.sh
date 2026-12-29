#!/usr/bin/env bash
# SPOILER: create upstream changes and two colliding server edits.
set -euo pipefail
repo=/home/learner/intranet
origin=/srv/git/intranet.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Set up the shared intranet project and its contributors.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Staff intranet

The application reads defaults from `config/app.conf`.
Run `./healthcheck.sh` before deploying the site.
S
commit '2026-02-01T09:00:00+0000' 'Document the intranet'
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
mkdir -p "$repo/config"
cat > "$repo/config/app.conf" <<'S'
# Upload policy
max_upload_mb=20
allowed_uploads=pdf,png
upload_scan=enabled

# Session policy
session_minutes=30
session_cookie=secure
login_attempts=5
lock_minutes=15

# Mail delivery
mail_sender=intranet@example.test
mail_queue=enabled

# Site display
site_name=Staff Portal
notice_color=blue
support_email=help@example.test
S
commit '2026-02-02T09:00:00+0000' 'Configure intranet defaults'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
cat > "$repo/healthcheck.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
for file in config/app.conf maintenance.html; do
  [[ -s $file ]] || { echo "Missing or empty: $file" >&2; exit 1; }
done
if ! grep -E '^max_upload_mb=[0-9]+$' config/app.conf >/dev/null; then
  echo 'Invalid upload limit.' >&2
  exit 1
fi
if ! grep -F '</html>' maintenance.html >/dev/null; then
  echo 'Maintenance page is incomplete.' >&2
  exit 1
fi
echo 'Intranet files are ready.'
S
chmod +x "$repo/healthcheck.sh"
commit '2026-02-03T09:00:00+0000' 'Check deployment files'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The server has an urgent local setting and a temporary page.
sed -i 's/max_upload_mb=20/max_upload_mb=50/' "$repo/config/app.conf"
echo '<html><body>Temporarily unavailable</body></html>' > "$repo/maintenance.html"
chown learner:learner "$repo/config/app.conf" "$repo/maintenance.html"

# A teammate publishes separate configuration work and the official page.
peer=/tmp/intranet-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Omar Reed' GIT_AUTHOR_EMAIL='omar@example.test'
export GIT_COMMITTER_NAME='Omar Reed' GIT_COMMITTER_EMAIL='omar@example.test'
sed -i 's/notice_color=blue/notice_color=green/' "$peer/config/app.conf"
cat > "$peer/maintenance.html" <<'S'
<html><body><h1>Staff Portal maintenance</h1><p>Please return shortly.</p></body></html>
S
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-04T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-04T09:00:00+0000' as_learner git -C "$peer" commit -m 'Prepare maintenance notice' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
