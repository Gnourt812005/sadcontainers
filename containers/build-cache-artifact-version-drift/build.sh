#!/usr/bin/env bash
# Compile the application's local source inputs during image builds.
set -euo pipefail
version=$(cat release.txt)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
gcc -O2 -Wall -Wextra -Werror -I deps "-DRELEASE_VERSION=\"$version\"" \
    src/release-probe.c -o "$1"
