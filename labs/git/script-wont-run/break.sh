#!/usr/bin/env bash
# SPOILER: create the project and its fault.
set -euo pipefail
repo=/home/learner/site-tools
origin=/srv/git/site-tools.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Create the shared project as the learner owns both repositories.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Site tools

Run `./deploy.sh` to prepare a static site deployment.
S
commit '2026-03-01T09:00:00+0000' 'Document deployment'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
mkdir -p "$repo/lib"
cat > "$repo/lib/common.sh" <<'S'
site_name=orchard
release_dir=public
S
cat > "$repo/lib/preflight.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
. ./lib/common.sh
if [[ -z $site_name || -z $release_dir ]]; then
  echo 'Site settings are incomplete.' >&2
  exit 1
fi
printf 'Ready: %s\n' "$site_name"
S
commit '2026-03-02T09:00:00+0000' 'Add deployment preflight'
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
cat > "$repo/deploy.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./lib/common.sh
if ! ./lib/preflight.sh; then
  echo 'Deployment preflight failed.' >&2
  exit 1
fi
printf 'Deploying %s from %s\n' "$site_name" "$release_dir"
S
commit '2026-03-03T09:00:00+0000' 'Deploy the site'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The author's working copy can execute both scripts despite their recorded modes.
git_repo config core.fileMode false
chmod +x "$repo/deploy.sh" "$repo/lib/preflight.sh"
