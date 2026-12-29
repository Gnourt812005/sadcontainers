# stale-branch: SMS settings behind the team

**Level:** Medium · **Time:** 30m · **Tags:** git, branches

In `~/notifier`, your four commits on `feature/sms` are already shared, but the branch is weeks behind `main`. The team accepts only a linear history based on the latest `main`. Your work adds SMS delivery and sets the retry limit to 5; the team changed the retry delay to 30 seconds.

**Task:**

- Put the four original commits, in order with their subjects and authors, directly on the current origin `main`, with no other commits or merges on `feature/sms`.
- Make local and origin `feature/sms` match, leaving origin `main` unchanged.
- Keep both teams' settings and make `./check-config.sh` pass on the shared branch, unchanged from `main`.

Check: `make lab-check NAME=stale-branch` (from the repo root, on your host).
