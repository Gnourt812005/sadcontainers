#!/usr/bin/env bash
# SPOILER: all four faults ship in compose.yaml (URL, model, stream flag) and the
# Containerfile (root-owned /out); nothing more to do at break time.
set -euo pipefail
