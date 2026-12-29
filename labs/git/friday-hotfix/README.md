# friday-hotfix: a refund fix for production

**Level:** Easy · **Time:** 20m · **Tags:** git, branches

Production uses `release/2.4` in `~/refunds`. Ticket PAY-311 was fixed on `main`, but other work on `main` is not ready for production.

**Task:**

- Add everything belonging to PAY-311 to `origin/release/2.4`, keeping its existing history and adding nothing else.
- Keep `origin/main` unchanged. Negative refunds must be rejected; zero and positive refunds must be accepted.

Check: `make lab-check NAME=friday-hotfix` (from the repo root, on your host).
