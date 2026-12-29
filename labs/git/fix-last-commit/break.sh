#!/usr/bin/env bash
# SPOILER: create the project and its history.
set -euo pipefail
repo=/home/learner/status-page
origin=/srv/git/status-page.git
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
# Status page

Open `index.html` in a browser, or run `./preview.sh` for a text preview.
Incident notes are kept in `incidents.txt`.
S
commit '2026-01-10T09:00:00+0000' 'Document the status page'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
cat > "$repo/index.html" <<'S'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>Service status</title>
</head>
<body>
  <h1>Service status</h1>
  <p>All systems operational.</p>
  <h2>Recent incidents</h2>
  <p>See incidents.txt for the incident log.</p>
</body>
</html>
S
commit '2026-01-11T09:00:00+0000' 'Add service status page'
export GIT_AUTHOR_NAME='Nora Diaz' GIT_AUTHOR_EMAIL='nora@example.test'
export GIT_COMMITTER_NAME='Nora Diaz' GIT_COMMITTER_EMAIL='nora@example.test'
cat > "$repo/incidents.txt" <<'S'
2026-01-05: API latency elevated for 12 minutes.
2026-01-06: API latency returned to normal.
S
cat > "$repo/preview.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if [[ ! -s index.html || ! -f incidents.txt ]]; then
  echo 'Page or incident log is missing.' >&2
  exit 1
fi
sed -e 's/<[^>]*>/ /g' -e '/^[[:space:]]*$/d' index.html
printf '\nRecent incident log:\n'
cat incidents.txt
S
chmod +x "$repo/preview.sh"
commit '2026-01-12T09:00:00+0000' 'Add incident log and text preview'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Start the feature from the shared main and make the incomplete commit.
git_repo switch -c feature/incident-banner >/dev/null
sed -i '/<title>Service status<\/title>/a\  <link rel="stylesheet" href="banner.css">' "$repo/index.html"
sed -i 's|  <p>All systems operational.</p>|  <p class="incident">We are investigating an incident.</p>|' "$repo/index.html"
commit '2026-01-13T09:00:00+0000' 'Add incident banner for OPS-118'
cat > "$repo/banner.css" <<'S'
.incident {
  background: #fff3cd;
  color: #533f03;
  padding: 1rem;
}
S
cat >> "$repo/README.md" <<'S'

Review: confirm the support contact before launch.
S
chown learner:learner "$repo/banner.css" "$repo/README.md"
