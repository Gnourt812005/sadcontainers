# Writing a lab

A lab is a folder `labs/<topic>/<name>/` with four scripts and a README, proven by `make lab-verify NAME=<name>`.
**Read `labs/processes/log-hog/` first: it is the reference lab.** All commands run from the repo root.

Scenarios must be **your own**: your own story, names, paths and values. Common *kinds* of failure are fair game; another site's scenario text, setup or solution is not.

## Files
| File | Role | Rules |
|---|---|---|
| `README.md` | the only file the player reads | `# <name>: <short title>`, a blank line, `**Level:** <Easy\|Medium\|Hard> · **Time:** <limit, e.g. 15m> · **Tags:** <a, b>` (exactly this form: `make list` and the TUI parse it), then the **symptom** and the **task**, then the check command. Never hint at the root cause or the tools. |
| `break.sh` | creates the fault | Runs as root inside a freshly booted lab, via stdin. Write configs/scripts with heredocs. Long-running processes: `setsid -f …` or a systemd unit (then `systemctl daemon-reload` + `enable --now`). Ends with the fault active and stable. Fast: < 5 s. |
| `check.sh` | exit 0 = solved | Runs as root via stdin. Test the **end result** (output, file state, service answers), not how it was fixed. Print a one-line reason on failure. < 10 s. |
| `solution.sh` | reference fix | Runs as root via stdin, after `break.sh`. Minimal and realistic: what a good admin would do. |
| `Containerfile` | optional | Only if packages are needed: `FROM localhost/labs-base:1` + `apt-get install --no-install-recommends …`. Needs PostgreSQL, MariaDB or Go/gcc? Use a shared flavor (`FROM localhost/labs-base-pg:1`, `-mariadb:1`, `-build:1`), so the heavy packages are stored once. Never install packages in `break.sh`. |

Start every script with `#!/usr/bin/env bash` and a `# SPOILER: …` comment line. Comments explain the *why* (players may read them after solving).

## Stack labs
Several containers debugged from the host. Same files, plus `compose.yaml` (its presence makes the lab a stack lab) and any build contexts next to it.
- `lab.sh` copies the lab folder **minus README/break/check/solution** to `~/.cache/platform-engineer-labs/<name>/`, runs `podman-compose -p lab-<name> up -d --build` there, then `break.sh`. The player's shell is a host shell in that copy.
- `break.sh`, `check.sh`, `solution.sh` run **on the host** as the user (not root), with cwd = the work copy and `$LAB_PROJECT` = `lab-<name>`. Containers are named `${LAB_PROJECT}_<service>_1`. Faults may also live in the copied files.
- **Every service needs** `labels: ["io.github.platform-engineer.labs=1"]`, or the runner refuses the stack.
- No host-side changes outside the work copy. Publish ports only as `127.0.0.1:<port ≥ 1024>:…` (pick unusual ones, 8700–8999). Images: build `FROM localhost/labs-base:1` (or a flavor) or a small official image; tag any image your scripts build with a name that appears in the lab's files, so `lab.sh rm` can find and remove it. No downloads in break/check.
- Containers in a stack don't need systemd: plain `command:` processes are fine.

## Base image
Debian 13, real systemd (PID 1), user `learner` with passwordless sudo. Tools: procps, psmisc (`fuser`, `killall`), lsof, iproute2 (`ss`), curl, strace, vim-tiny, nano, less, man. No Python, nginx, Postgres, etc. unless your Containerfile adds them.

## Steps
1. Write the files.
2. `make lab-verify NAME=<name>` until it prints `✅ VERIFIED`. It boots fresh, runs break, requires check to **fail**, runs solution, requires check to **pass**.
3. **Shortcut tests:** think of 2 wrong or lazy fixes (kill only the child, delete the file, restart without fixing the config…). Boot with `make lab NAME=<name>`, apply the wrong fix, run `check`: it must fail. If one passes, tighten `check.sh` and go back to step 2.
4. Play it once as a player would, from the README alone.

## Quality bar
- **No spoilers inside the lab.** Comments in `break.sh` are fine (players never see it), but files that `break.sh` *writes into the lab* must read like a real server's: no hints.
- **Faults should look healthy at first glance.** Prefer a fault that runs and quietly does the wrong thing over one that prints a loud error.
- **Checks poll and exit early** (e.g. every 0.5 s, up to 9 s). Use a fixed wait only when proving something stays unchanged.
- **Guard against faking the result** when it's cheap (the right unit really ran, the right process really serves).
- **Do-type labs** (find/compute an answer): `break.sh` generates the data, randomised where sensible; `check.sh` recomputes the answer on every run. Never store the answer in the lab.
- **Time:** your own estimate for a focused player (Easy 10–20m, Medium 25–35m, Hard 35–45m).

## Gotchas
- `break.sh` output is hidden by `lab.sh`; you only see it when `break.sh` fails.
- Processes started from `podman exec` die with the exec session unless detached (`setsid -f`, redirect stdin/stdout/stderr).
