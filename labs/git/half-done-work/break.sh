#!/usr/bin/env bash
# SPOILER: create the project and its Git history.
set -euo pipefail
repo=/home/learner/storefront
origin=/srv/git/storefront.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Start the shared repository with a teammate-owned history.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'

# Build a small project before the scenario begins.
mkdir -p "$repo/config"
echo '# Storefront' > "$repo/README.md"
commit '2026-02-01T09:00:00+0000' 'Document storefront'
printf 'support_email=old@shop.example.test\nsearch_enabled=false\n' > "$repo/config/site.env"
commit '2026-02-02T09:00:00+0000' 'Configure storefront'
echo 'Welcome to the shop' > "$repo/index.txt"
commit '2026-02-03T09:00:00+0000' 'Add storefront welcome'
git_repo push -u origin main >/dev/null 2>&1

# Give the feature its own committed starting point.
git_repo switch -c feature/search >/dev/null
echo 'Search is coming soon.' >> "$repo/index.txt"
echo 'search_mode=prefix' >> "$repo/config/site.env"
commit '2026-02-04T09:00:00+0000' 'Introduce search page'
git_repo push -u origin feature/search >/dev/null 2>&1

# Leave both tracked and untracked search work unfinished.
sed -i 's/search_enabled=false/search_enabled=true/' "$repo/config/site.env"
echo 'Search should include product names.' > "$repo/search-notes.txt"
chown learner:learner "$repo/config/site.env" "$repo/search-notes.txt"
