# leaked-key: payment settings

**Level:** Medium · **Time:** 30m · **Tags:** git, history

Your `~/billing` project has five local commits on `main` ready to share. A payment key got into one of the commits and has already been rotated.

**Task:**

- Publish the work of all your commits on origin `main` above its original tip, retaining the subjects of the three unrelated commits.
- Keep `config/payments.env` and its non-secret settings, with an empty `PAYMENT_KEY=`.
- Ensure the old key is absent from every object in origin and from all history reachable from local branches or stashes.

Check: `make lab-check NAME=leaked-key` (from the repo root, on your host).
