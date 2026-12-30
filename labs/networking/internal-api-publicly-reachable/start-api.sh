#!/usr/bin/env bash
set -euo pipefail
nft -f /etc/payroll/ruleset.nft
exec python3 /opt/payroll/app.py
