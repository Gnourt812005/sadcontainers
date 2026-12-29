#!/usr/bin/env bash
# SPOILER: create a versioned project with an incomplete CI checkout.
set -euo pipefail
repo=/home/learner/agent
origin=/srv/git/agent.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Seed the project's history with distinct contributors.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Inventory agent

Run `./version.sh` to identify the build.
Run `./ci/run.sh` to report the version used by CI.
S
commit '2026-01-10T09:00:00+0000' 'Document the inventory agent'
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
cat > "$repo/version.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
git describe --tags --always --match 'v[0-9]*' 2>/dev/null | grep '^v' || echo unknown
S
chmod +x "$repo/version.sh"
commit '2026-01-11T09:00:00+0000' 'Report the build version'
git_repo tag v2.3.0
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
cat > "$repo/agent.conf" <<'S'
# Inventory collection defaults
site=central
interval_seconds=60
batch_size=100
retry_limit=3
retry_delay_seconds=5
log_level=info
output_format=json
include_serial=true
include_model=true
include_location=true
retain_days=7
S
commit '2026-01-12T09:00:00+0000' 'Configure inventory collection'
mkdir -p "$repo/ci"
cat > "$repo/ci/run.sh" <<'S'
#!/usr/bin/env bash
set -eu
url=${CI_REPO_URL:-file:///srv/git/agent.git}
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
git clone --depth 1 --no-tags "$url" "$dir/agent" >/dev/null 2>&1
"$dir/agent/version.sh"
S
chmod +x "$repo/ci/run.sh"
commit '2026-01-13T09:00:00+0000' 'Report the CI build version'
git_repo push -u origin main --tags >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
