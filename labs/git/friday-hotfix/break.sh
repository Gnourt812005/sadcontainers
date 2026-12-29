#!/usr/bin/env bash
# SPOILER: create the project and its Git history.
set -euo pipefail
repo=/home/learner/refunds
origin=/srv/git/refunds.git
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
cat > "$repo/README.md" <<'S'
# Refunds
Run ./refund.sh AMOUNT to validate a refund in cents.
S
commit '2026-01-05T09:00:00+0000' 'Document refunds'
cat > "$repo/refund.sh" <<'S'
#!/usr/bin/env bash
set -eu
amount=${1:?amount required}
echo "Accepted: $amount"
S
chmod +x "$repo/refund.sh"
commit '2026-01-06T09:00:00+0000' 'Accept refund requests'
echo 'currency=USD' > "$repo/refunds.conf"
commit '2026-01-07T09:00:00+0000' 'Set refund currency'
git_repo push -u origin main >/dev/null 2>&1

# The release has its own history that production must retain.
git_repo switch -c release/2.4 >/dev/null
echo 'release=2.4' >> "$repo/refunds.conf"
commit '2026-01-08T09:00:00+0000' 'Record release version'
git_repo push -u origin release/2.4 >/dev/null 2>&1

# The ticket fix is separated by unrelated work on main.
git_repo switch main >/dev/null
cat > "$repo/refund.sh" <<'S'
#!/usr/bin/env bash
set -eu
amount=${1:?amount required}
if (( amount <= 0 )); then echo 'Refund rejected'; exit 1; fi
echo "Accepted: $amount"
S
commit '2026-01-09T09:00:00+0000' 'PAY-311: reject invalid refunds'
echo 'reporting=preview' > "$repo/reporting.conf"
commit '2026-01-10T09:00:00+0000' 'Enable preview reporting'
sed -i 's/amount <= 0/amount < 0/' "$repo/refund.sh"
commit '2026-01-11T09:00:00+0000' 'PAY-311: allow zero refunds'
git_repo push origin main >/dev/null 2>&1
git_repo switch release/2.4 >/dev/null
