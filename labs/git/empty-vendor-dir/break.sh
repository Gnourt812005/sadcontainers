#!/usr/bin/env bash
# SPOILER: create a moved theme repository and an uninitialized checkout.
set -euo pipefail
repo=/home/learner/dashboard
origin=/srv/git/dashboard.git
theme=/srv/git/theme.git
peer=/tmp/dashboard-theme-seed
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Local file transports are needed for this entirely offline lab.
git config --system protocol.file.allow always
mkdir -p /srv/git/old /home/learner
chown -R learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$theme" >/dev/null
as_learner git clone "$theme" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$peer/theme.conf" <<'S'
layout=dashboard-v1
accent=indigo
S
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-04-01T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-01T09:00:00+0000' as_learner git -C "$peer" commit -m 'Add dashboard theme' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1

# Seed the project while the old location still resolves.
as_learner git clone --bare "$theme" /srv/git/old/theme.git >/dev/null 2>&1
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
cat > "$repo/README.md" <<'S'
# Dashboard

Run `./build.sh` to prepare the dashboard.
Shared repositories now live directly under `/srv/git`.
S
commit '2026-04-02T09:00:00+0000' 'Document dashboard'
export GIT_AUTHOR_NAME="Ravi Shah" GIT_AUTHOR_EMAIL="ravi@example.test"
export GIT_COMMITTER_NAME="Ravi Shah" GIT_COMMITTER_EMAIL="ravi@example.test"
cat > "$repo/build.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if [[ ! -f vendor/theme/theme.conf ]]; then
  echo 'The dashboard theme is unavailable.' >&2
  exit 1
fi
. ./vendor/theme/theme.conf
if [[ ${layout:-} != dashboard-v1 || -z ${accent:-} ]]; then
  echo 'The dashboard theme is incompatible.' >&2
  exit 1
fi
printf 'Dashboard ready with %s accent.\n' "$accent"
S
chmod +x "$repo/build.sh"
commit '2026-04-03T09:00:00+0000' 'Build the dashboard'
export GIT_AUTHOR_NAME="Nina Park" GIT_AUTHOR_EMAIL="nina@example.test"
export GIT_COMMITTER_NAME="Nina Park" GIT_COMMITTER_EMAIL="nina@example.test"
cat > "$repo/dashboard.conf" <<'S'
# Dashboard defaults
refresh_seconds=60
panels=summary,activity
region=central
S
commit '2026-04-04T09:00:00+0000' 'Set dashboard defaults'
as_learner git -C "$repo" submodule add /srv/git/old/theme.git vendor/theme >/dev/null 2>&1
commit '2026-04-05T09:00:00+0000' 'Include dashboard theme'
git_repo push -u origin main >/dev/null 2>&1

# A newer incompatible theme remains available at the moved location.
sed -i 's/dashboard-v1/dashboard-v2/' "$peer/theme.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-04-06T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-06T09:00:00+0000' as_learner git -C "$peer" commit -m 'Introduce new theme layout' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer" /srv/git/old/theme.git "$repo"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# A normal clone leaves the recorded theme uninitialized.
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
