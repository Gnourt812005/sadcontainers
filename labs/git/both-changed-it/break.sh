#!/usr/bin/env bash
# SPOILER: create the scenario.
set -euo pipefail
repo=/home/learner/gateway
origin=/srv/git/gateway.git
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
echo '# Gateway' > "$repo/README.md"
commit '2026-03-01T09:00:00+0000' 'Document gateway'
cat > "$repo/gateway.conf" <<'S'
# Customer traffic
orders timeout=30 retries=2

# User profiles
# Account lookup
# Authentication
# Sessions
users timeout=20 retries=2

# Catalog services
catalog timeout=25 retries=2
search timeout=15 retries=3

# Background services
billing timeout=35 retries=2
inventory timeout=40 retries=3

# Internal services
metrics timeout=10 retries=1

# Reporting services
# Reports are generated asynchronously.
# They use their own upstream.
# End of shared upstreams.
S
commit '2026-03-02T09:00:00+0000' 'Configure upstreams'
cat > "$repo/validate.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
line_number=0
while IFS= read -r line || [[ -n $line ]]; do
  line_number=$((line_number + 1))
  [[ -z $line || $line == \#* ]] && continue
  if [[ ! $line =~ ^[a-z]+\ timeout=[0-9]+\ retries=[0-9]+$ ]]; then
    printf 'Invalid gateway.conf line %s: %s\n' "$line_number" "$line" >&2
    exit 1
  fi
done < gateway.conf
echo 'Gateway configuration is valid.'
S
chmod +x "$repo/validate.sh"
commit '2026-03-03T09:00:00+0000' 'Validate upstream settings'
git_repo push -u origin main >/dev/null 2>&1

# Continue as the learner using the image identity.
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo switch -c feature/timeouts >/dev/null
sed -i 's/orders timeout=30/orders timeout=45/' "$repo/gateway.conf"
commit '2026-03-04T09:00:00+0000' 'Increase orders timeout'
echo 'reports timeout=60 retries=3' >> "$repo/gateway.conf"
commit '2026-03-05T09:00:00+0000' 'Add reports upstream'
git_repo push -u origin feature/timeouts >/dev/null 2>&1

# The platform team advances main from a separate clone.
peer=/tmp/gateway-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
sed -i 's/orders timeout=30 retries=2/orders timeout=30 retries=4/' "$peer/gateway.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-03-06T09:00:00+0000' GIT_COMMITTER_DATE='2026-03-06T09:00:00+0000' as_learner git -C "$peer" commit -m 'Increase orders retries' >/dev/null
sed -i 's/timeout=/timeout_s=/g' "$peer/gateway.conf" "$peer/validate.sh"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-03-07T09:00:00+0000' GIT_COMMITTER_DATE='2026-03-07T09:00:00+0000' as_learner git -C "$peer" commit -m 'Name timeouts in seconds' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo fetch origin >/dev/null 2>&1
