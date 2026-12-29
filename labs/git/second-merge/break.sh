#!/usr/bin/env bash
# SPOILER: create the scenario.
set -euo pipefail
repo=/home/learner/shipping
origin=/srv/git/shipping.git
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
cat > "$repo/README.md" <<'S'
# Shipping desk

Run `./dispatch.sh ORDER` to prepare a shipment.
Run `./track.sh ORDER CARRIER` to look up a shipment.
S
commit '2026-02-01T09:00:00+0000' 'Document the shipping desk'
cat > "$repo/shipping.conf" <<'S'
# Dispatch defaults
priority=normal
packing=standard
insurance=basic

# Customer notifications
notice=email
retry=2

# Service region
region=domestic
currency=USD
warehouse=central
S
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
commit '2026-02-02T09:00:00+0000' 'Configure shipment dispatch'
cat > "$repo/dispatch.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./shipping.conf
order=${1:-}
if [[ -z $order ]]; then
  echo 'An order number is required.' >&2
  exit 1
fi
printf 'Order %s: %s dispatch\n' "$order" "$priority"

# Packing instructions accompany every order.
printf 'Packing: %s\n' "$packing"
printf 'Insurance: %s\n' "$insurance"

# The region determines the fulfillment desk.
printf 'Region: %s\n' "$region"
printf 'Warehouse: %s\n' "$warehouse"
S
cat > "$repo/smoke.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if ! ./dispatch.sh ORDER-12 >/dev/null; then
  echo 'Dispatch failed.' >&2
  exit 1
fi
echo 'Dispatch is ready.'
S
chmod +x "$repo/dispatch.sh" "$repo/smoke.sh"
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
commit '2026-02-03T09:00:00+0000' 'Prepare shipments'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Deliver tracking, take it out, then merge its independent fix.
git_repo switch -c feature/tracking >/dev/null
cat > "$repo/carriers.txt" <<'S'
parcel
freight
S
cat > "$repo/track.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
order=${1:-}
carrier=${2:-}
if [[ -z $order || -z $carrier ]] || ! grep -Fx "$carrier" carriers.txt >/dev/null; then
  echo 'Provide an order and a supported carrier.' >&2
  exit 1
fi
printf 'Tracking %s with %s\n' "$order" "$carrier"
S
chmod +x "$repo/track.sh"
commit '2026-05-01T09:00:00+0000' 'Add carrier tracking lookup'
sed -i '/# Dispatch defaults/a tracking=enabled' "$repo/shipping.conf"
sed -i '/printf.*dispatch/a printf "Tracking: %s\\n" "$tracking"' "$repo/dispatch.sh"
commit '2026-05-02T09:00:00+0000' 'Include tracking in dispatch'
cat >> "$repo/smoke.sh" <<'S'
if ! ./track.sh ORDER-12 parcel >/dev/null; then
  echo 'Tracking failed.' >&2
  exit 1
fi
S
commit '2026-05-03T09:00:00+0000' 'Check tracking lookups'
git_repo push -u origin feature/tracking >/dev/null 2>&1
git_repo switch main >/dev/null
GIT_COMMITTER_DATE='2026-05-04T09:00:00+0000' git_repo merge --no-ff feature/tracking -m 'Merge tracking' >/dev/null
GIT_COMMITTER_DATE='2026-05-04T09:00:00+0000' git_repo commit --amend --no-edit --date='2026-05-04T09:00:00+0000' >/dev/null
GIT_COMMITTER_DATE='2026-05-05T09:00:00+0000' git_repo revert -m 1 HEAD --no-edit >/dev/null
GIT_COMMITTER_DATE='2026-05-05T09:00:00+0000' git_repo commit --amend --no-edit --date='2026-05-05T09:00:00+0000' >/dev/null
git_repo switch feature/tracking >/dev/null
sed -i 's/retry=2/retry=3/' "$repo/shipping.conf"
commit '2026-05-06T09:00:00+0000' 'Retry tracking notices'
git_repo push origin feature/tracking >/dev/null 2>&1
git_repo switch main >/dev/null
GIT_COMMITTER_DATE='2026-05-07T09:00:00+0000' git_repo merge --no-ff feature/tracking -m 'Merge tracking fix' >/dev/null
GIT_COMMITTER_DATE='2026-05-07T09:00:00+0000' git_repo commit --amend --no-edit --date='2026-05-07T09:00:00+0000' >/dev/null

# A teammate's later dispatch change is already shared.
peer=/tmp/shipping-peer
git_repo push origin main >/dev/null 2>&1
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
sed -i 's/Region: %s/Delivery region: %s/' "$peer/dispatch.sh"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-05-08T09:00:00+0000' GIT_COMMITTER_DATE='2026-05-08T09:00:00+0000' as_learner git -C "$peer" commit -m 'Clarify delivery region' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo pull --ff-only origin main >/dev/null 2>&1
