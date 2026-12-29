#!/usr/bin/env bash
# SPOILER: correct the configuration and publish the staged work.
set -euo pipefail
repo=/home/learner/webshop
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Retain the documented delivery service and the staged threshold.
sed -i '/^service=express$/d' "$repo/config/shipping.conf"
git_repo add config/shipping.conf
git_repo commit -m 'SHOP-42: Update free shipping threshold' >/dev/null
git_repo push origin main >/dev/null 2>&1
