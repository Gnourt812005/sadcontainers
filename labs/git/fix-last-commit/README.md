# fix-last-commit: finish the incident banner

**Level:** Easy · **Time:** 15m · **Tags:** git, commits

In `~/status-page` on `feature/incident-banner`, your last unpushed commit adds the incident banner to the page, but names ticket OPS-118. The new `banner.css` is also needed. You have an unfinished note in `README.md`.

**Task:**

- Put exactly one commit on the original parent, retaining the page change and adding `banner.css`, with subject `Add incident banner for OPS-181`.
- Publish that commit on `origin/feature/incident-banner` and leave local and origin branch tips equal. Leave `main` unchanged locally and on origin.
- Keep the unfinished README note uncommitted in the working tree.

Check: `make lab-check NAME=fix-last-commit` (from the repo root, on your host).
