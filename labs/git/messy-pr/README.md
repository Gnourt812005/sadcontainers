# messy-pr: a reviewable export

**Level:** Medium · **Time:** 30m · **Tags:** git, history

Your CSV export in `~/reports` is on `feature/csv-export` locally and on origin. Its seven work-in-progress commits mix code and documentation, and the branch contains an unwanted `debug.log`. A teammate has since updated `main`.

**Task:**

- Put the finished export on the latest origin `main` as exactly two commits: the first changes only `src/`, and the second only `docs/`.
- Keep the final export and documentation contents, exclude `debug.log` from both commits, and give both commits meaningful subjects that do not start with `wip`, `fixup`, or `tmp`.
- Make origin `feature/csv-export` match the local branch, and leave origin `main` unchanged.

Check: `make lab-check NAME=messy-pr` (from the repo root, on your host).
