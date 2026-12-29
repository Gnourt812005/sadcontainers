# stuck-midway: deployment notes interrupted

**Level:** Easy · **Time:** 15m · **Tags:** git, branches

A colleague helped in `~/deploy-notes` and left your repository in a strange state. You cannot switch branches, and you want your work back as it was.

**Task:**

- Check out `feature/rollback` at its original tip, with no operation in progress and no tracked changes.
- Keep `todo.txt` untracked with its original content, and leave local and origin `main` unchanged.

Check: `make lab-check NAME=stuck-midway` (from the repo root, on your host).
