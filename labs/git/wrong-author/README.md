# wrong-author: timesheet attribution

**Level:** Easy · **Time:** 20m · **Tags:** git, history

In `~/timesheet`, four unpushed commits on `main` include your work and Maya's contribution. Your work is credited to your personal identity instead of Sam Learner <sam@example.test>.

**Task:**

- Publish the four commits on origin `main` after its current history, preserving their order, subjects, contents and Maya's authorship.
- Give your commits your work identity as author; no published commit in this series should use your personal identity as author or committer.
- Make local `main` match origin `main`, and ensure future commits in this clone use your work identity.

Check: `make lab-check NAME=wrong-author` (from the repo root, on your host).
