#!/usr/bin/env bash
# SPOILER: inspect the recovered history and its delivered files.
set -uo pipefail
repo=/home/learner/invoicer
origin=/srv/git/invoicer.git
base=70376b028926c7759790a448a85f94b588e64da5
as_learner() { runuser -u learner -- "$@" </dev/null 2>/dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
git_origin() { as_learner git --git-dir="$origin" "$@"; }
fail() { echo "$1"; exit 1; }

# The shared main remains at the original teammate commit.
[[ $(git_origin rev-parse refs/heads/main) == "$base" && $(git_repo rev-parse refs/heads/main) == "$base" ]] || fail 'Main has changed.'
tip=refs/heads/feature/pdf
git_repo merge-base --is-ancestor "$base" "$tip" || fail 'The feature branch does not build on its original base.'

# Each recovered commit must carry its own contribution and original author.
subjects=('Start PDF invoice renderer' 'Render the invoice customer' 'Render the invoice total' 'Finish the HTML invoice')
lines=('render_header() {' 'render_customer() {' 'render_total() {' 'render_header')
details=('<!doctype html>' 'Customer: %s' 'Total: %s' '</body></html>')
for i in 0 1 2 3; do
  found=0
  while read -r commit; do
    if [[ $(git_repo show -s --format='%an <%ae>|%s' "$commit") == "Sam Learner <sam@example.test>|${subjects[$i]}" ]]; then
      if git_repo show "$commit:pdf/render.sh" | grep -Fx "${lines[$i]}" >/dev/null && git_repo show "$commit:pdf/render.sh" | grep -F "${details[$i]}" >/dev/null; then found=1; break; fi
    fi
  done < <(git_repo rev-list "$base..$tip")
  [[ $found == 1 ]] || fail 'The feature branch is missing afternoon work.'
done

# The finished renderer and the later note must both survive.
for line in "${lines[@]}"; do
  git_repo show "$tip:pdf/render.sh" | grep -Fx "$line" >/dev/null || fail 'The finished invoice renderer is incomplete.'
done
for detail in "${details[@]}"; do
  git_repo show "$tip:pdf/render.sh" | grep -F "$detail" >/dev/null || fail 'The finished invoice renderer is incomplete.'
done
[[ $(git_repo ls-tree "$tip" pdf/render.sh) == '100755 '* ]] || fail 'The invoice renderer is not executable.'
found=0
while read -r commit; do
  if [[ $(git_repo show -s --format='%an <%ae>|%s' "$commit") == 'Sam Learner <sam@example.test>|Document invoice delivery' ]] && [[ $(git_repo show "$commit:delivery.txt") == 'Send invoices to the customer after review.' ]]; then found=1; break; fi
done < <(git_repo rev-list "$base..$tip")
[[ $found == 1 && $(git_repo show "$tip:delivery.txt") == 'Send invoices to the customer after review.' ]] || fail 'The later delivery work is missing from the feature branch.'
[[ -z $(git_repo status --porcelain) ]] || fail 'The working tree is not clean.'
