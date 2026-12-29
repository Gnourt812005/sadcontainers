#!/usr/bin/env bash
# SPOILER: edit the leaking commit before publishing the local history.
set -euo pipefail
repo=/home/learner/billing
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Pause the interactive replay at the commit that added the key.
editor=$(mktemp /tmp/billing-editor.XXXXXX)
cat > "$editor" <<'S'
#!/usr/bin/env bash
sed -i '/Configure payment service/s/^pick /edit /' "$1"
S
chmod 755 "$editor"
GIT_SEQUENCE_EDITOR="$editor" git_repo rebase -i origin/main >/dev/null 2>&1
rm -f "$editor"

# Keep the other settings and let Git drop the now-empty removal commit.
sed -i 's/^PAYMENT_KEY=.*/PAYMENT_KEY=/' "$repo/config/payments.env"
chown learner:learner "$repo/config/payments.env"
git_repo add config/payments.env
git_repo commit --amend --no-edit >/dev/null
if ! GIT_EDITOR=true git_repo rebase --continue >/dev/null 2>&1; then
  git_repo rebase --skip >/dev/null 2>&1
fi

git_repo push origin main >/dev/null 2>&1
