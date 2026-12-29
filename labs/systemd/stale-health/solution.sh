#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Two real faults: the timer points at a unit that does not exist, and the
# probe checks the wrong port. Fix both, then restart the timer.
sed -i 's/^Unit=healthd-chek.service$/Unit=healthd.service/' /etc/systemd/system/healthd.timer
sed -i 's#127.0.0.1:8081/healthz#127.0.0.1:8080/healthz#' /usr/local/sbin/healthd-check
systemctl daemon-reload
systemctl restart healthd.timer
