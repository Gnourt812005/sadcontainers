#!/usr/bin/env bash
# SPOILER: apply a reference fix.
set -euo pipefail
repo=/home/learner/gateway
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Bring the platform changes into the feature branch.
git_repo merge --no-commit origin/main >/dev/null 2>&1 || :

# Keep both sides of the orders setting and update the added upstream.
sed -i '/^<<<<<<< /,/^>>>>>>> /c\orders timeout_s=45 retries=4' "$repo/gateway.conf"
sed -i 's/^reports timeout=/reports timeout_s=/' "$repo/gateway.conf"
chown learner:learner "$repo/gateway.conf"
git_repo add gateway.conf
git_repo commit -m 'Combine gateway settings' >/dev/null
git_repo push origin feature/timeouts >/dev/null 2>&1
