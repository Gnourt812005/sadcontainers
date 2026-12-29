# logrotate-reload-wrong-pid: missing telemetry records

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash, systemd

The `telemetry-writer` service continues running, but its visible log at `/var/log/telemetry/events.log` stays small and deleted log files remain open. Records are expected to keep arriving in the current log as logs rotate.

**Task:** restore reliable logging through rotation while keeping the service active. Two successive forced rotations must leave no deleted log files open by the service.

Check: `make lab-check NAME=logrotate-reload-wrong-pid` (from the repo root, on your host).
