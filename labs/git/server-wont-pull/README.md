# server-wont-pull: the intranet server is behind

**Level:** Medium · **Time:** 30m · **Tags:** git, working-tree

`~/intranet` is the server checkout. Before tonight's deploy, `git pull` refuses to update it. The server's emergency upload limit must survive; the hand-made `maintenance.html` should be replaced by the team's page.

**Task:**

- Put the emergency upload limit on origin `main` on top of the current upstream history, keeping all upstream configuration changes and the team's maintenance page.
- Make local `main` match origin `main`, with a clean working tree. Preserve the rest of the project and make `./healthcheck.sh` pass.

Check: `make lab-check NAME=server-wont-pull` (from the repo root, on your host).
