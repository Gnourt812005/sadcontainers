#!/usr/bin/env bash
# SPOILER: create the project and its local work.
set -euo pipefail
repo=/home/learner/reports
origin=/srv/git/reports.git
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
export GIT_AUTHOR_NAME='Luis Moreno' GIT_AUTHOR_EMAIL='luis@example.test'
export GIT_COMMITTER_NAME='Luis Moreno' GIT_COMMITTER_EMAIL='luis@example.test'

# Luis maintains a small set of sample monthly figures.
printf '# Reports\n\nMonthly figures are stored in data/monthly.tsv.\n' > "$repo/README.md"
commit '2026-04-06T09:00:00+0000' 'Introduce reporting project'
mkdir -p "$repo/data"
printf 'month\ttotal\n2026-01\t1200\n2026-02\t1450\n' > "$repo/data/monthly.tsv"
commit '2026-04-06T11:00:00+0000' 'Add monthly totals'
printf 'Amounts are in dollars.\n' > "$repo/data/NOTES.md"
commit '2026-04-06T14:00:00+0000' 'Explain report units'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# The draft alternates between exporter code, documentation, and both.
git_repo switch -c feature/csv-export >/dev/null
mkdir -p "$repo/src" "$repo/docs"
printf '#!/usr/bin/env bash\nset -eu\n' > "$repo/src/export-csv.sh"
chmod +x "$repo/src/export-csv.sh"
commit '2026-04-07T09:00:00+0000' 'wip exporter'
printf '# CSV export\n\nExport the monthly totals for a spreadsheet.\n' > "$repo/docs/csv-export.md"
commit '2026-04-07T10:00:00+0000' 'docs draft'
printf 'root=$(cd "$(dirname "$0")/.." && pwd)\n' >> "$repo/src/export-csv.sh"
printf '\nRun the script from any directory.\n' >> "$repo/docs/csv-export.md"
commit '2026-04-07T11:00:00+0000' 'fix paths'
cat >> "$repo/src/export-csv.sh" <<'S'
awk 'BEGIN { FS="\t"; OFS="," } { print $1, $2 }' "$root/data/monthly.tsv"
S
printf 'export started\n' > "$repo/debug.log"
commit '2026-04-07T12:00:00+0000' 'tmp diagnostics'
printf '\nUsage: `./src/export-csv.sh`\n' >> "$repo/docs/csv-export.md"
commit '2026-04-07T13:00:00+0000' 'typo in guide'
printf '# Monthly values are tab separated.\n' >> "$repo/src/export-csv.sh"
printf '\nThe output has month and total columns.\n' >> "$repo/docs/csv-export.md"
commit '2026-04-07T14:00:00+0000' 'more fixes'
printf '\nThe first row names the columns.\n' >> "$repo/docs/csv-export.md"
commit '2026-04-07T15:00:00+0000' 'wip final notes'
git_repo push -u origin feature/csv-export >/dev/null 2>&1

# Luis updates main from a separate clone after the draft was published.
tmp=$(mktemp -d /tmp/reports-team.XXXXXX)
chown learner:learner "$tmp"
as_learner git clone "$origin" "$tmp/work" >/dev/null 2>&1
printf 'Reports are reviewed at the end of each month.\n' > "$tmp/work/SCHEDULE.md"
chown learner:learner "$tmp/work/SCHEDULE.md"
as_learner git -C "$tmp/work" add .
GIT_AUTHOR_NAME='Luis Moreno' GIT_AUTHOR_EMAIL='luis@example.test' GIT_COMMITTER_NAME='Luis Moreno' GIT_COMMITTER_EMAIL='luis@example.test' GIT_AUTHOR_DATE='2026-04-08T09:00:00+0000' GIT_COMMITTER_DATE='2026-04-08T09:00:00+0000' as_learner git -C "$tmp/work" commit -m 'Document reporting schedule' >/dev/null
as_learner git -C "$tmp/work" push origin main >/dev/null 2>&1
rm -rf "$tmp"
