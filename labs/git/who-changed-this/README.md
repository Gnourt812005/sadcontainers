# who-changed-this: trace a timeout

**Level:** Easy · **Time:** 15m · **Tags:** git, history

In `~/scheduler`, `request_timeout` in `scheduler.conf` used to be 30 and is now 5. The team needs to know which change introduced that value.

**Task:**

- Write the full hash of the commit that changed `request_timeout` from 30 to 5 into `~/answer.txt`.
- Keep the local and origin `main` branches unchanged and the scheduler working tree clean.

Check: `make lab-check NAME=who-changed-this` (from the repo root, on your host).
