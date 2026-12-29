#!/usr/bin/env bash
# SPOILER: the reference answer. Runs as root inside the lab via stdin; the bisect itself runs as learner.
# git bisect finds the first bad commit between the root commit (good) and HEAD (bad).
# The run script separates a build failure (exit 125 = skip this commit) from a test failure (exit 1 = bad).
set -euo pipefail
runuser -u learner -- bash -s <<'INNER'
set -euo pipefail
export GOCACHE=/var/cache/go-build GOTOOLCHAIN=local
cd /home/learner/wordstats
git bisect start HEAD "$(git rev-list --max-parents=0 HEAD)"
found=$(git bisect run sh -c 'go test -count=1 -run "^\$" ./... >/dev/null 2>&1 || exit 125; go test -count=1 ./... >/dev/null 2>&1' \
  | sed -n 's/^\([0-9a-f]\{40\}\) is the first bad commit$/\1/p')
git bisect reset >/dev/null
echo "$found" > /home/learner/answer.txt
INNER
