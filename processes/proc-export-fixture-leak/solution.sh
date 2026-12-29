#!/usr/bin/env bash
# SPOILER: use live process data and have the supervisor automatically reap children.
set -euo pipefail
sed -i 's|^PROC_ROOT=.*|PROC_ROOT=/proc|' /etc/worker-monitor/environment
# SIG_IGN makes the kernel collect exited children without blocking the HTTP server.
sed -i '/^import subprocess$/a import signal\nsignal.signal(signal.SIGCHLD, signal.SIG_IGN)' /usr/local/libexec/batch-supervisor.py
systemctl restart batch-supervisor.service worker-monitor.service
