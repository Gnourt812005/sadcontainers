#!/usr/bin/env bash
# SPOILER: export depends on parser commits that were replaced during review.
set -euo pipefail
repo=/home/learner/ledger
origin=/srv/git/ledger.git
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Establish a useful project before either feature starts.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Nora Bell' GIT_AUTHOR_EMAIL='nora@example.test'
export GIT_COMMITTER_NAME='Nora Bell' GIT_COMMITTER_EMAIL='nora@example.test'
cat > "$repo/README.md" <<'S'
# Pocket Ledger

Records contain an account and an integer amount in cents, separated by |.
Use ./test.sh to check the sample ledger.
CSV export accepts --header and --total before the input file.
S
commit '2026-08-03T09:00:00+0000' 'Describe the ledger format'
cat > "$repo/sample.ledger" <<'S'
coffee|425
books|1800
S
commit '2026-08-04T09:00:00+0000' 'Add a sample ledger'
cat > "$repo/test.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
fail() { echo "$1" >&2; exit 1; }
[[ -s sample.ledger ]] || fail 'The sample ledger is missing.'
rows=0
while IFS='|' read -r account cents; do
  [[ $account =~ ^[a-z]+$ ]] || fail 'Invalid sample account.'
  [[ $cents =~ ^[0-9]+$ ]] || fail 'Invalid sample amount.'
  rows=$((rows + 1))
done < sample.ledger
[[ $rows == 2 ]] || fail 'Expected two sample records.'
echo 'Ledger tests passed.'
S
chmod +x "$repo/test.sh"
commit '2026-08-05T09:00:00+0000' 'Check sample records'
git_repo push -u origin main >/dev/null 2>&1

# The original parser has two identifiable teammate commits, without a lasting marker.
export GIT_AUTHOR_NAME='Eli Moss' GIT_AUTHOR_EMAIL='eli@example.test'
export GIT_COMMITTER_NAME='Eli Moss' GIT_COMMITTER_EMAIL='eli@example.test'
git_repo switch -c feature/parser >/dev/null
cat > "$repo/parser.sh" <<'S'
#!/usr/bin/env bash
# Shared record reader for ledger tools.
read_entry() {
  local record=$1
  if [[ $record != *'|'* ]]; then
    echo 'Record needs an account and amount.' >&2
    return 1
  fi
  account=${record%%|*}
  cents=${record#*|}
  [[ -n $account ]] || {
    echo 'Account is empty.' >&2
    return 1
  }
}
S
commit '2026-08-06T09:00:00+0000' 'Parse ledger records'
sed -i '/  cents=${record#\*|}/a\  [[ $cents =~ ^[0-9]+$ ]] || { echo "Amount must be cents." >\&2; return 1; }' "$repo/parser.sh"
commit '2026-08-07T09:00:00+0000' 'Validate ledger amounts'
git_repo push -u origin feature/parser >/dev/null 2>&1

# Three learner changes build on that implementation.
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo switch -c feature/export >/dev/null
cat > "$repo/export.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./parser.sh
input=${1:?ledger file required}
[[ -r $input ]] || { echo 'Ledger file is unreadable.' >&2; exit 1; }
while IFS= read -r record || [[ -n $record ]]; do
  read_entry "$record"
  printf '%s,%s\n' "$account" "$cents"
done < "$input"
S
chmod +x "$repo/export.sh"
commit '2026-08-10T09:00:00+0000' 'Add CSV export'
sed -i '/^input=/i\if [[ ${1:-} == --header ]]; then\n  printf "account,cents\\n"\n  shift\nfi' "$repo/export.sh"
commit '2026-08-11T09:00:00+0000' 'Add export header'
sed -i '/^input=/i\with_total=false\nif [[ ${1:-} == --total ]]; then\n  with_total=true\n  shift\nfi\ntotal=0' "$repo/export.sh"
sed -i '/  read_entry/a\  total=$((total + cents))' "$repo/export.sh"
cat >> "$repo/export.sh" <<'S'
if $with_total; then
  printf 'TOTAL,%s\n' "$total"
fi
S
commit '2026-08-12T09:00:00+0000' 'Add export total'
git_repo push -u origin feature/export >/dev/null 2>&1

# Review lands separately, changing the parser API and strengthening its tests.
peer=$(mktemp -d /tmp/ledger-peer.XXXXXX)
chown learner:learner "$peer"
as_learner git clone "$origin" "$peer" >/dev/null 2>&1
as_learner git -C "$peer" merge --squash origin/feature/parser >/dev/null
sed -i 's/read_entry()/decode_record()/' "$peer/parser.sh"
sed -i 's/\[\[ -n $account \]\]/[[ $account =~ ^[a-z]+$ ]]/; s/Account is empty./Account must contain lowercase letters./' "$peer/parser.sh"
cat >> "$peer/test.sh" <<'S'
. ./parser.sh
decode_record 'tea|250' || fail 'Parser rejected a valid record.'
[[ $account == tea && $cents == 250 ]] || fail 'Parser returned incorrect fields.'
if decode_record 'tea|oops' 2>/dev/null; then
  fail 'Parser accepted an invalid amount.'
fi
if [[ -e export.sh ]]; then
  [[ -x export.sh ]] || fail 'Export is not executable.'
  actual=$(./export.sh --header --total sample.ledger) || fail 'Export failed.'
  expected=$(printf 'account,cents\ncoffee,425\nbooks,1800\nTOTAL,2225')
  [[ $actual == "$expected" ]] || fail 'CSV export has incorrect records, header or total.'
  actual=$(./export.sh sample.ledger) || fail 'Plain export failed.'
  [[ $actual == $'coffee,425\nbooks,1800' ]] || fail 'Plain CSV export is incorrect.'
fi
echo 'Parser and available export tests passed.'
S
chown -R learner:learner "$peer"
export GIT_AUTHOR_NAME='Eli Moss' GIT_AUTHOR_EMAIL='eli@example.test'
export GIT_COMMITTER_NAME='Eli Moss' GIT_COMMITTER_EMAIL='eli@example.test'
as_learner git -C "$peer" add .
GIT_AUTHOR_DATE='2026-08-14T09:00:00+0000' GIT_COMMITTER_DATE='2026-08-14T09:00:00+0000' as_learner git -C "$peer" commit -m 'Ship reviewed ledger parser' >/dev/null
as_learner git -C "$peer" push origin main >/dev/null 2>&1
as_learner git -C "$peer" push origin --delete feature/parser >/dev/null 2>&1
rm -rf "$peer"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
git_repo branch -D feature/parser >/dev/null
git_repo fetch --prune origin >/dev/null 2>&1
