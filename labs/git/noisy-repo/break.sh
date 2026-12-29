#!/usr/bin/env bash
# SPOILER: create the scenario.
set -euo pipefail
repo=/home/learner/newsletter
origin=/srv/git/newsletter.git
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
mkdir -p "$repo/config" "$repo/build"
echo '# Newsletter' > "$repo/README.md"
commit '2026-01-01T09:00:00+0000' 'Document newsletter'
echo 'site_name=Dispatch' > "$repo/config/local.env.example"
commit '2026-01-02T09:00:00+0000' 'Add example settings'
cat > "$repo/build.sh" <<'S'
#!/usr/bin/env bash
set -eu
mkdir -p build
printf '<h1>Dispatch</h1>\n<!-- Built at %s -->\n' "$(date +%s%N)" > build/index.html
S
chmod +x "$repo/build.sh"
echo '<h1>Dispatch</h1>' > "$repo/build/index.html"
echo 'site_name=Dispatch' > "$repo/config/local.env"
commit '2026-01-03T09:00:00+0000' 'Add site builder'
printf 'build/\nconfig/local.env\n' > "$repo/.gitignore"
commit '2026-01-04T09:00:00+0000' 'Ignore local output'
git_repo push -u origin main >/dev/null 2>&1

# Continue as the learner using the image identity.
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# Preserve a local setting and make the tracked build output visibly stale.
echo 'site_name=Sam local edition' > "$repo/config/local.env"
chown learner:learner "$repo/config/local.env"
as_learner bash -c 'cd "$1" && ./build.sh' _ "$repo"
