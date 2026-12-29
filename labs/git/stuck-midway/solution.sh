#!/usr/bin/env bash
# SPOILER: restore the branch before the interrupted operation.
set -euo pipefail

# Abort restores the original branch and leaves the untracked note alone.
runuser -u learner -- git -C /home/learner/deploy-notes rebase --abort </dev/null
