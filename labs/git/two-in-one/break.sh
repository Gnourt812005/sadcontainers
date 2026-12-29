#!/usr/bin/env bash
# SPOILER: create the scenario.
set -euo pipefail
repo=/home/learner/portal
origin=/srv/git/portal.git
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
printf '# portal\n\nRun ./render.sh to inspect the portal display.\n' > "$repo/README.md"
commit '2026-02-01T09:00:00+0000' 'Document the project'
cat > "$repo/settings.conf" <<'S'
# Display
stylesheet=light.css
contrast=normal
spacing=comfortable

# Language and navigation
locale=en
timezone=UTC
navigation=expanded
landing=dashboard
help=enabled
search=enabled

# Profile
avatar=none
avatar_size=small
S
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
commit '2026-02-02T09:00:00+0000' 'Set default preferences'
cat > "$repo/light.css" <<'S'
body { background: white; color: black; }
a { color: navy; }
S
cat > "$repo/render.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./settings.conf
printf 'Stylesheet: %s; avatar: %s\n' "$stylesheet" "$avatar"
S
chmod +x "$repo/render.sh"
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
commit '2026-02-03T09:00:00+0000' 'Render portal preferences'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Interleave feature commits; the last commit changes both feature areas.
git_repo switch -c feature/profile >/dev/null
cat > "$repo/dark.css" <<'S'
body { background: #181818; color: #eee; }
S
sed -i 's/stylesheet=light.css/stylesheet=dark.css/' "$repo/settings.conf"
commit '2026-02-04T09:00:00+0000' 'Add dark stylesheet'
cat > "$repo/avatar.sh" <<'S'
#!/usr/bin/env bash
set -eu
name=${1:?name required}
printf 'Profile: %s\n' "$name"
S
chmod +x "$repo/avatar.sh"
sed -i 's/avatar=none/avatar=initials/' "$repo/settings.conf"
commit '2026-02-05T09:00:00+0000' 'Add profile avatars'
echo 'a { color: #9cf; }' >> "$repo/dark.css"
sed -i 's/contrast=normal/contrast=high/' "$repo/settings.conf"
commit '2026-02-06T09:00:00+0000' 'Improve dark theme contrast'
sed -i 's/avatar=initials/avatar=photo/' "$repo/settings.conf"
sed -i 's/Profile: /Photo for: /' "$repo/avatar.sh"
commit '2026-02-07T09:00:00+0000' 'Show profile photos'
sed -i -e 's/spacing=comfortable/spacing=compact/' -e 's/avatar_size=small/avatar_size=large/' "$repo/settings.conf"
echo 'button { border: 1px solid #aaa; }' >> "$repo/dark.css"
echo 'echo "Photo size: large"' >> "$repo/avatar.sh"
commit '2026-02-08T09:00:00+0000' 'Polish display and profile'
