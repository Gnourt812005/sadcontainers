#!/usr/bin/env bash
# SPOILER: create a price list with a noisy feature change.
set -euo pipefail
repo=/home/learner/pricelist
origin=/srv/git/pricelist.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Seed a useful price list with distinct teammate history.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test' GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
printf '# Price list\n\nCatalog entries contain plan, monthly cents and tax percent.\n' > "$repo/README.md"
commit '2026-02-01T09:00:00+0000' 'Document price list'
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test' GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
cat > "$repo/catalog.csv" <<'S'
plan,monthly_cents,tax_percent
starter,900,5
standard,1900,5
business,3900,5
enterprise,7900,5
archive,300,5
reports,500,5
support,1200,5
storage,700,5
backup,400,5
analytics,1000,5
export,200,5
S
commit '2026-02-02T09:00:00+0000' 'Add service prices'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test' GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
mkdir -p "$repo/tools"
printf '@echo off\r\necho Import catalog.csv into the pricing system\r\n' > "$repo/tools/import.bat"
commit '2026-02-03T09:00:00+0000' 'Add Windows import reminder'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The editor rewrites the entire file while changing one rate.
git_repo switch -c feature/tax-rate >/dev/null
sed -i 's/^standard,1900,5$/standard,1900,8/; s/$/\r/' "$repo/catalog.csv"
commit '2026-02-04T09:00:00+0000' 'Update standard tax rate'
git_repo push -u origin feature/tax-rate >/dev/null 2>&1
