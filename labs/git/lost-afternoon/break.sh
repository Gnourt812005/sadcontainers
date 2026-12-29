#!/usr/bin/env bash
# SPOILER: create the project and its local work.
set -euo pipefail
repo=/home/learner/invoicer
origin=/srv/git/invoicer.git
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
export GIT_AUTHOR_NAME='Nora Patel' GIT_AUTHOR_EMAIL='nora@example.test'
export GIT_COMMITTER_NAME='Nora Patel' GIT_COMMITTER_EMAIL='nora@example.test'

# Nora's invoice renderer starts with a plain text heading.
cat > "$repo/invoice.sh" <<'S'
#!/usr/bin/env bash
set -eu
customer=${1:?customer required}
printf 'Invoice for %s\n' "$customer"
S
chmod +x "$repo/invoice.sh"
commit '2026-03-02T09:00:00+0000' 'Start invoice renderer'
printf '# Invoicer\n\nRun ./invoice.sh CUSTOMER to render an invoice.\n' > "$repo/README.md"
commit '2026-03-02T11:00:00+0000' 'Document invoice rendering'
cat >> "$repo/invoice.sh" <<'S'
printf 'Thank you for your business.\n'
S
commit '2026-03-02T14:00:00+0000' 'Add invoice closing line'
git_repo push -u origin main >/dev/null 2>&1
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Four related changes add an HTML invoice suitable for conversion to PDF.
git_repo switch -c feature/pdf >/dev/null
mkdir -p "$repo/pdf"
cat > "$repo/pdf/render.sh" <<'S'
#!/usr/bin/env bash
set -eu
render_header() {
  printf '<!doctype html>\n<html><body>\n<h1>Invoice</h1>\n'
}
S
chmod +x "$repo/pdf/render.sh"
commit '2026-03-03T10:00:00+0000' 'Start PDF invoice renderer'
git_repo switch main >/dev/null; git_repo switch feature/pdf >/dev/null
cat >> "$repo/pdf/render.sh" <<'S'
render_customer() {
  printf '<p>Customer: %s</p>\n' "$1"
}
S
commit '2026-03-03T11:00:00+0000' 'Render the invoice customer'
git_repo switch main >/dev/null; git_repo switch feature/pdf >/dev/null
cat >> "$repo/pdf/render.sh" <<'S'
render_total() {
  printf '<p>Total: %s</p>\n' "$1"
}
S
commit '2026-03-03T12:00:00+0000' 'Render the invoice total'
git_repo switch main >/dev/null; git_repo switch feature/pdf >/dev/null
cat >> "$repo/pdf/render.sh" <<'S'
render_header
render_customer "${1:?customer required}"
render_total "${2:?total required}"
printf '</body></html>\n'
S
commit '2026-03-03T13:00:00+0000' 'Finish the HTML invoice'
git_repo switch main >/dev/null; git_repo switch feature/pdf >/dev/null

# The cleanup lost those commits; the delivery note was added afterwards.
git_repo reset --hard origin/main >/dev/null
printf 'Send invoices to the customer after review.\n' > "$repo/delivery.txt"
commit '2026-03-03T17:00:00+0000' 'Document invoice delivery'
