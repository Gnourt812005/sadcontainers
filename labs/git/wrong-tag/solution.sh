#!/usr/bin/env bash
# SPOILER: move the annotated release label to the version commit.
set -euo pipefail
repo=/home/learner/exporter
as_learner() { runuser -u learner -- "$@" </dev/null; }

# Select the commit that introduced the release version.
release=$(as_learner git -C "$repo" log --format=%H --grep='^Release version 3.2.0$' -1)
as_learner git -C "$repo" tag -a -f v3.2.0 "$release" -m 'Release 3.2.0' >/dev/null
as_learner git -C "$repo" push --force origin refs/tags/v3.2.0 >/dev/null 2>&1
