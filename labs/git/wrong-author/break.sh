#!/usr/bin/env bash
# SPOILER: create the project and its fault.
set -euo pipefail
repo=/home/learner/timesheet
origin=/srv/git/timesheet.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Create the shared project as the learner owns both repositories.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Timesheet

Run `./hours.sh HOURS RATE` to calculate a fee in whole units.
S
commit '2026-01-10T09:00:00+0000' 'Document timesheet'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
cat > "$repo/hours.sh" <<'S'
#!/usr/bin/env bash
set -eu
hours=${1:-}
rate=${2:-}
if [[ ! $hours =~ ^[0-9]+$ || ! $rate =~ ^[0-9]+$ ]]; then
  echo 'Supply whole hours and a whole rate.' >&2
  exit 1
fi
# Calculate the charge before any adjustment.
fee=$((hours * rate))
printf 'Hours: %s\n' "$hours"
printf 'Rate: %s\n' "$rate"
printf 'Fee: %s\n' "$fee"
S
chmod +x "$repo/hours.sh"
commit '2026-01-11T09:00:00+0000' 'Calculate fees'
export GIT_AUTHOR_NAME='Nina Park' GIT_AUTHOR_EMAIL='nina@example.test'
export GIT_COMMITTER_NAME='Nina Park' GIT_COMMITTER_EMAIL='nina@example.test'
cat > "$repo/team.conf" <<'S'
team=operations
currency=USD
S
commit '2026-01-12T09:00:00+0000' 'Set team defaults'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Local identity overrides the image identity for the unpublished series.
git_repo config user.name sammy
git_repo config user.email sam.home@example.test
echo 'rounding=whole' >> "$repo/team.conf"
commit '2026-02-01T09:00:00+0000' 'Record rounding policy'
echo 'Hours are recorded in whole units.' >> "$repo/README.md"
commit '2026-02-02T09:00:00+0000' 'Explain recorded hours'
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
echo 'approval=manager' >> "$repo/team.conf"
commit '2026-02-03T09:00:00+0000' 'Require manager approval'
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL
echo 'Send completed timesheets to the operations desk.' >> "$repo/README.md"
commit '2026-02-04T09:00:00+0000' 'Document submission'
