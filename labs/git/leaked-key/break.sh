#!/usr/bin/env bash
# SPOILER: create the project and its local work.
set -euo pipefail
repo=/home/learner/billing
origin=/srv/git/billing.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Start with a shared repository owned by the learner.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Amina Yusuf' GIT_AUTHOR_EMAIL='amina@example.test'
export GIT_COMMITTER_NAME='Amina Yusuf' GIT_COMMITTER_EMAIL='amina@example.test'

# Amina's billing helper reads the payment configuration when displaying it.
printf '# Billing\n\nRun ./payment-info.sh to inspect payment settings.\n' > "$repo/README.md"
commit '2026-05-04T09:00:00+0000' 'Introduce billing helper'
mkdir -p "$repo/config"
printf 'PAYMENT_MODE=test\nPAYMENT_TIMEOUT=15\nPAYMENT_KEY=\n' > "$repo/config/payments.env"
commit '2026-05-04T11:00:00+0000' 'Add payment defaults'
cat > "$repo/payment-info.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./config/payments.env
printf 'Mode: %s\nTimeout: %s seconds\n' "$PAYMENT_MODE" "$PAYMENT_TIMEOUT"
S
chmod +x "$repo/payment-info.sh"
commit '2026-05-04T14:00:00+0000' 'Display payment settings'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The local changes include a rotated key and a later removal of that key.
printf 'currency=USD\n' > "$repo/currency.conf"
commit '2026-05-05T09:00:00+0000' 'Set billing currency'
printf 'PAYMENT_MODE=test\nPAYMENT_TIMEOUT=30\nPAYMENT_KEY=lab-key-copper-8472\n' > "$repo/config/payments.env"
commit '2026-05-05T10:00:00+0000' 'Configure payment service'
printf 'net_days=30\n' > "$repo/terms.conf"
commit '2026-05-05T11:00:00+0000' 'Set payment terms'
printf 'email=accounts@example.test\n' > "$repo/contact.conf"
commit '2026-05-05T12:00:00+0000' 'Add billing contact'
printf 'PAYMENT_MODE=test\nPAYMENT_TIMEOUT=30\nPAYMENT_KEY=\n' > "$repo/config/payments.env"
commit '2026-05-05T13:00:00+0000' 'Clear payment key'
