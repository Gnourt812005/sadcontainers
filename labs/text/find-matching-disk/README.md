# find-matching-disk: find the one disk that fits

**Level:** Easy · **Time:** 15m · **Tags:** data-processing, json, linux-bash

The fleet inventory at `/var/lib/fleet/disks.json` lists several hundred disks as JSON.
Someone needs one disk with a specific profile. They remember its properties, not its id.

**Task:** find the single disk `id` that meets **all** of these:

- `kind` is `ssd`
- capacity is at least 400 GiB
- `provisioned_on` is between 2026-07-01 and 2026-09-30 (both days included)
- `read_iops` is at least 50000
- `latency_ms` is at most 0.5

Write only that id (for example `disk-1234`) to `/home/learner/disk-id.txt`.

Check: `make lab-check NAME=find-matching-disk` (from the repo root, on your host).
