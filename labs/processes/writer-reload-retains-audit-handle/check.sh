#!/usr/bin/env bash
# SPOILER: verify the original worker, retired inode, and live delivery to both outputs.
set -u
fail() { echo "$1"; exit 1; }
read -r original_pid original_start < /var/lib/parcel-writer/original-process || fail 'original worker record is missing'
retired=/var/log/parcel-writer/retired.log
[[ -f $retired && ! -L $retired ]] || fail 'the retired file is missing'
[[ $(stat -c '%d:%i' "$retired") == "$(cat /var/lib/parcel-writer/retired-identity)" ]] || fail 'the retired file was replaced'
worker_ok() {
    [[ $(systemctl show -p MainPID --value parcel-writer.service) == "$original_pid" ]] &&
    [[ -r /proc/$original_pid/stat ]] &&
    [[ $(awk '{print $22}' "/proc/$original_pid/stat") == "$original_start" ]] &&
    systemctl is-active --quiet parcel-writer.service
}
worker_ok || fail 'the original worker is not running'
# A reload is asynchronous; allow the worker time to close its old descriptors.
for ((i=0; i<8; i++)); do
    if ! fuser "$retired" >/dev/null 2>&1; then break; fi
    sleep 0.5
done
fuser "$retired" >/dev/null 2>&1 && fail 'a process still holds the retired file open'
token="check-$(cat /proc/sys/kernel/random/uuid)"
printf '%s\n' "$token" >> /var/spool/parcel-writer/jobs.in || fail 'cannot submit a job'
for ((i=0; i<8; i++)); do
    if grep -Fxq "job $token" /var/log/parcel-writer/jobs.log 2>/dev/null &&
       grep -Fxq "audit $token" /var/log/parcel-writer/audit.log 2>/dev/null; then
        worker_ok || fail 'the original worker is not running'
        fuser "$retired" >/dev/null 2>&1 && fail 'a process still holds the retired file open'
        echo 'worker delivered the job and released the retired file'
        exit 0
    fi
    sleep 0.5
done
fail 'a new job did not reach both replacement outputs'
