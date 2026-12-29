#!/usr/bin/env bash
# SPOILER: create the transcript to be analyzed.
set -euo pipefail
mkdir -p /srv/operations
cat > /srv/operations/transcript.txt <<'DATA'
2026-11-18T08:00:00Z|Mira|Queue-ready checks start; the queue is ready.
2026-11-18T08:01:00Z|Owen|Workers can't start until the queue is ready.
2026-11-18T08:02:00Z|Mira|The queue isn't ready: workers can’t start.
2026-11-18T08:03:00Z|Nia|Check the queue, check the workers, check again.
2026-11-18T08:04:00Z|Owen|Ready workers report queue-ready; check again.
2026-11-18T08:05:00Z|Nia|Don't retry the queue; don’t restart workers.
2026-11-18T08:06:00Z|Mira|Ready or not, the queue and workers need a check.
2026-11-18T08:07:00Z|Owen|Check again: ready workers start the queue.
2026-11-18T08:08:00Z|Nia|It's ready; it’s ready. Queue workers start again.
2026-11-18T08:09:00Z|Mira|Queue's stable; queue’s stable. Check workers again.
2026-11-18T08:10:00Z|Owen|'Ready' means ready, not 'start-start'.
DATA
chmod 644 /srv/operations/transcript.txt
