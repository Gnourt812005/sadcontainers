#!/usr/bin/env bash
# SPOILER: stage a change behind repository-wide commit checks.
set -euo pipefail
repo=/home/learner/webshop
origin=/srv/git/webshop.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Establish the shop and its team conventions before enabling checks.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test' GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Webshop delivery

Run `./quote.sh` to show the shipping settings.
S
cat > "$repo/CONTRIBUTING.md" <<'S'
# Contributing

Every commit subject must start with a ticket reference like `SHOP-123:`.
Run the project checks before sharing changes.
S
commit '2026-03-01T09:00:00+0000' 'Document delivery service'
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test' GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
mkdir -p "$repo/config"
cat > "$repo/config/shipping.conf" <<'S'
# Shipping defaults
# Use standard delivery for ordinary orders.
service=standard
region=domestic
currency=USD

# Costs are in cents.
base_cents=500
free_over_cents=5000

# Customer notifications
notice=email
retry=2
S
cat > "$repo/quote.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. config/shipping.conf
printf 'Service: %s\nRegion: %s\nBase: %s cents\n' "$service" "$region" "$base_cents"
S
chmod +x "$repo/quote.sh"
commit '2026-03-02T09:00:00+0000' 'Configure delivery quotes'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test' GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
mkdir -p "$repo/.githooks"
cat > "$repo/.githooks/pre-commit" <<'S'
#!/usr/bin/env bash
set -eu
file=config/shipping.conf
[[ -f $file ]] || { echo 'Shipping configuration is missing.' >&2; exit 1; }
if ! awk -F= '/^[a-z_]+=/ { if (seen[$1]++) exit 1 }' "$file"; then
  echo 'Shipping configuration has duplicate keys.' >&2
  exit 1
fi
S
cat > "$repo/.githooks/commit-msg" <<'S'
#!/usr/bin/env bash
if ! grep -Eq '^SHOP-[0-9]+: .+' "$1"; then
  echo 'Commit subject needs a ticket reference.' >&2
  exit 1
fi
S
chmod +x "$repo/.githooks/"*
commit '2026-03-03T09:00:00+0000' 'Add commit checks'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# A teammate's later configuration change introduced a duplicate.
peer=/tmp/webshop-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Omar Reed' GIT_AUTHOR_EMAIL='omar@example.test' GIT_COMMITTER_NAME='Omar Reed' GIT_COMMITTER_EMAIL='omar@example.test'
printf '\nservice=express\n' >> "$peer/config/shipping.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-03-04T09:00:00+0000' GIT_COMMITTER_DATE='2026-03-04T09:00:00+0000' as_learner git -C "$peer" commit -m 'Adjust delivery service' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo pull --ff-only >/dev/null 2>&1
git_repo config core.hooksPath .githooks

# Stage the learner's requested update.
sed -i 's/free_over_cents=5000/free_over_cents=4500/' "$repo/config/shipping.conf"
git_repo add config/shipping.conf
