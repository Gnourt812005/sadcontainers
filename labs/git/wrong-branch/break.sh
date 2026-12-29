#!/usr/bin/env bash
# SPOILER: create a small project with local discount work on main.
set -euo pipefail
repo=/home/learner/pricing-api
origin=/srv/git/pricing-api.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# The shared repository starts with a teammate's small pricing tool.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Pricing API

Run `./price.sh QUANTITY` to calculate a price in cents.
S
commit '2026-01-12T09:00:00+0000' 'Document the pricing tool'
cat > "$repo/prices.conf" <<'S'
unit_cents=500
S
commit '2026-01-12T12:00:00+0000' 'Set the unit price'
cat > "$repo/price.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./prices.conf
quantity=${1:?quantity required}
printf '%s\n' "$((quantity * unit_cents))"
S
chmod +x "$repo/price.sh"
commit '2026-01-12T15:00:00+0000' 'Calculate order totals'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The learner's three changes belong together, but are still only local.
cat >> "$repo/prices.conf" <<'S'
bulk_minimum=10
bulk_percent=15
S
commit '2026-01-13T09:00:00+0000' 'Define bulk discount rules'
cat > "$repo/price.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./prices.conf
quantity=${1:?quantity required}
total=$((quantity * unit_cents))
if (( quantity >= bulk_minimum )); then
  total=$((total * (100 - bulk_percent) / 100))
fi
printf '%s\n' "$total"
S
commit '2026-01-13T12:00:00+0000' 'Apply bulk discounts'
cat >> "$repo/README.md" <<'S'

Orders of at least 10 items receive a 15% bulk discount.
S
commit '2026-01-13T15:00:00+0000' 'Document bulk discounts'

# This unfinished note overlaps the documented work and must survive.
cat >> "$repo/README.md" <<'S'

Review: round totals before invoicing.
S
chown learner:learner "$repo/README.md"
