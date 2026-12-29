#!/usr/bin/env bash
# SPOILER: create the project and its history.
set -euo pipefail
repo=/home/learner/alerts
origin=/srv/git/alerts.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Seed shared history with distinct teammates and fixed dates.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Maya Chen' GIT_AUTHOR_EMAIL='maya@example.test'
export GIT_COMMITTER_NAME='Maya Chen' GIT_COMMITTER_EMAIL='maya@example.test'
cat > "$repo/README.md" <<'S'
# Alert rules

Rules list a target, warning and critical percentages, and a duration in minutes.
Run `./check-rules.sh` before publishing changes.
S
commit '2026-01-10T09:00:00+0000' 'Document alert rule format'
export GIT_AUTHOR_NAME='Ravi Shah' GIT_AUTHOR_EMAIL='ravi@example.test'
export GIT_COMMITTER_NAME='Ravi Shah' GIT_COMMITTER_EMAIL='ravi@example.test'
mkdir -p "$repo/rules"
cat > "$repo/rules/disk.conf" <<'S'
# mount warn_percent critical_percent duration_minutes
/ 80 90 10
/var 75 88 15
/data 80 92 20
S
cat > "$repo/rules/cpu.conf" <<'S'
# target warn_percent critical_percent duration_minutes
all 75 90 10
S
cat > "$repo/rules/memory.conf" <<'S'
# target warn_percent critical_percent duration_minutes
all 80 95 10
S
commit '2026-01-11T09:00:00+0000' 'Add host alert rules'
export GIT_AUTHOR_NAME='Nora Diaz' GIT_AUTHOR_EMAIL='nora@example.test'
export GIT_COMMITTER_NAME='Nora Diaz' GIT_COMMITTER_EMAIL='nora@example.test'
cat > "$repo/check-rules.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
for file in rules/disk.conf rules/cpu.conf rules/memory.conf; do
  [[ -f $file ]] || { echo "Missing rule file: $file" >&2; exit 1; }
  while IFS= read -r line || [[ -n $line ]]; do
    [[ -z $line || $line == \#* ]] && continue
    read -r target warn critical duration extra <<< "$line"
    if [[ -n ${extra:-} || ! ${warn:-} =~ ^[0-9]+$ || ! ${critical:-} =~ ^[0-9]+$ || ! ${duration:-} =~ ^[0-9]+$ ]] ||
       (( 10#$warn < 1 || 10#$critical > 100 || 10#$warn >= 10#$critical || 10#$duration < 1 )); then
      printf 'Invalid rule in %s: %s\n' "$file" "$line" >&2
      exit 1
    fi
  done < "$file"
done
echo 'Alert rules are valid.'
S
chmod +x "$repo/check-rules.sh"
commit '2026-01-12T09:00:00+0000' 'Validate alert rules'
git_repo tag v2.0

# The next release adjusts the thresholds for the root mount.
sed -i 's|^/ 80 90 10$|/ 82 92 10|' "$repo/rules/disk.conf"
commit '2026-02-01T09:00:00+0000' 'Tune root disk thresholds'
git_repo tag v2.1
git_repo push -u origin main --tags >/dev/null 2>&1

# Teammates advance main with three mixed rule updates.
peer=/tmp/alerts-peer
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Omar Reed' GIT_AUTHOR_EMAIL='omar@example.test'
export GIT_COMMITTER_NAME='Omar Reed' GIT_COMMITTER_EMAIL='omar@example.test'
sed -i 's|^/ 82 92 10$|/ 95 90 10|' "$peer/rules/disk.conf"
echo 'Escalate sustained disk alerts to storage operations.' >> "$peer/README.md"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-02T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-02T09:00:00+0000' as_learner git -C "$peer" commit -m 'Adjust disk alert routing' >/dev/null
as_learner git -C "$peer" tag v2.2-rc1
sed -i 's|^/var 75 88 15$|/var 78 88 15|' "$peer/rules/disk.conf"
sed -i 's/^all 75 90 10$/all 80 92 5/' "$peer/rules/cpu.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-03T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-03T09:00:00+0000' as_learner git -C "$peer" commit -m 'Tune host saturation alerts' >/dev/null
sed -i 's|^/data 80 92 20$|/data 85 94 20|' "$peer/rules/disk.conf"
sed -i 's/^all 80 95 10$/all 85 96 15/' "$peer/rules/memory.conf"
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-02-04T09:00:00+0000' GIT_COMMITTER_DATE='2026-02-04T09:00:00+0000' as_learner git -C "$peer" commit -m 'Reduce noisy capacity alerts' >/dev/null
as_learner git -C "$peer" push origin main --tags >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Leave the learner on the current main.
git_repo pull --ff-only >/dev/null 2>&1
