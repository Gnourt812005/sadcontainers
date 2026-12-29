#!/usr/bin/env bash
# SPOILER: create the scenario.
set -euo pipefail
repo=/home/learner/checkout
origin=/srv/git/checkout.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Create the shared repository and the learner clone.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Build a small shared project with dated teammate commits.
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Checkout

## Payment

Orders use the standard payment flow.

## Basket

A basket can hold up to 40 items.

## Receipts

Receipts are sent by email.

## Support

Contact the operations team for help.
S
commit '2026-02-01T09:00:00+0000' 'Document checkout'
cat > "$repo/checkout.conf" <<'S'
# Checkout configuration

# Payment
currency=USD
payment=standard

# Basket
basket_limit=40
tax_mode=standard
shipping=standard

# Display
locale=en_US
receipt=email

# Operations
region=east
S
commit '2026-02-02T09:00:00+0000' 'Set checkout defaults'
cat > "$repo/smoke.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if ! grep -Fxq 'payment=standard' checkout.conf; then
  echo 'Checkout payment mode must be standard.' >&2
  exit 1
fi
echo 'Checkout smoke test passed.'
S
chmod +x "$repo/smoke.sh"
commit '2026-02-03T09:00:00+0000' 'Add checkout smoke test'
git_repo push -u origin main >/dev/null 2>&1

# Continue as the learner using the image identity.
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo switch -c feature/express-pay >/dev/null
sed -i '/Orders use the standard payment flow./a Express payment is available.' "$repo/README.md"
commit '2026-02-04T09:00:00+0000' 'Document express payment'
sed -i 's/payment=standard/payment=express/' "$repo/checkout.conf"
commit '2026-02-05T09:00:00+0000' 'Enable express payment'
sed -i '/payment=express/a express_fee=2' "$repo/checkout.conf"
commit '2026-02-06T09:00:00+0000' 'Set express fee'
git_repo switch main >/dev/null
GIT_AUTHOR_DATE='2026-02-06T12:00:00+0000' GIT_COMMITTER_DATE='2026-02-06T12:00:00+0000' git_repo merge --no-ff feature/express-pay -m 'Merge express payment' >/dev/null
git_repo push origin main feature/express-pay >/dev/null 2>&1

# Teammates advance the shared branch from a separate clone.
peer=/tmp/checkout-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
sed -i 's/region=east/region=west/' "$peer/checkout.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-07T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-07T09:00:00+0000' as_learner git -C "$peer" commit -m 'Set checkout region' >/dev/null
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
sed -i 's/Contact the operations team for help./Support: support@example.test/' "$peer/README.md"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-08T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-08T09:00:00+0000' as_learner git -C "$peer" commit -m 'Add support contact' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo pull --ff-only >/dev/null 2>&1
