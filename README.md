<p align="center">
  <img src="assets/logo.png" alt="SadContainers logo: a sad blue shipping container" width="280">
</p>

<h1 align="center">SadContainers</h1>

<p align="center"><b>Break-fix drills for Linux and containers, on your own machine.</b></p>

SadContainers is a local take on [SadServers](https://sadservers.com): you get a broken system and a time limit, then find and fix the fault.
The difference is where it runs. SadServers gives you a cloud VM; SadContainers boots each lab as a rootless Podman container (or a small compose stack) on your laptop.

- **Local and free:** no account, no VM queue; everything runs and stays on your machine.
- **Fast retries:** a lab boots in seconds, so you can reset and try again until the fix sticks.
- **Checked for you:** every lab has a checker that also rejects shortcuts, plus a timer and saved results in the TUI.

**151 labs:** 45 Easy, 89 Medium, 17 Hard, across processes, systemd, networking, storage, web, databases, containers, git, and a few detective mysteries.

> The scenarios are **our own**. They follow the common *kinds* of failure that SadServers covers, but no SadServers text, setup or solution is copied. SadContainers is not affiliated with SadServers. Anything that needs a real kernel or VM (kernel modules, real disks, reboots) is better practised on SadServers itself.

## Quick start

Needs rootless Podman with `podman-compose`, and Go to run the TUI. Network is used only to build images (apt).

```
git clone https://github.com/Gnourt812005/sadcontainers.git && cd sadcontainers
make tui                        # browse, filter, play with a timer (recommended)
make list                       # labs by topic, with level and tags
make list TAG=systemd           # only labs with that tag
make lab NAME=log-hog           # boot, break, open a shell as 'learner' (sudo works)
make lab-check NAME=log-hog     # solved?
make lab-reset NAME=log-hog     # start over
make lab-down                   # remove all lab containers and lab images (only ours)
make lab-clean                  # lab-down + the shared base images (ALL=1: + the images labs pull)
```

## Playing

**In `make tui`:** `tab` switches topic in the sidebar, `/` searches, `l`/`s`/`t` filter by level, status and tag. Pick a lab and press enter. You get a shell inside it with a countdown in the prompt. In the lab, press `F2` at the prompt to open or close a popup with the task and commands (your half-typed command stays). `help` lists the lab commands: `task` prints the task, `check` checks your fix (on failure you're back in the shell with the reason), `giveup` ends the attempt, `exit` pauses to the menu. When time runs out it checks for you. `make lab` gives the same commands, without a timer. Your results are saved locally (`_foundation/progress.json`, not committed).

**Disk:** when a lab ends (TUI finish, `giveup`, `lab.sh rm`) its containers *and* images are removed, so only the shared bases stay (`labs-base` and flavors like `labs-base-pg`, about 1.5 GB when all are built; a flavor is built the first time a lab needs it). Replaying a lab rebuilds it (seconds to a minute, needs network for apt). `LAB_KEEP_IMAGES=1` keeps a lab's images.

## Layout

```
labs/<topic>/<name>/   the labs, one folder each
_foundation/           how labs are made: runner, base images, TUI (README)
assets/                logo
```

Each topic folder under `labs/` holds labs; in a lab, read only `README.md`. `break.sh`, `check.sh`, `solution.sh` are **spoilers**.

Most labs give you a shell inside one container. **Stack labs** (folder has a `compose.yaml`) run several containers: your shell is on your host, in a copy of the lab under `~/.cache/platform-engineer-labs/`, and you debug with `podman` / `podman-compose`. They only ever touch containers labelled as lab containers.

| `labs/` folder | Topic |
|---|---|
| `processes/` | processes, signals, open files, pipes |
| `systemd/` | units, timers, journal |
| `networking/` | ports, sockets, HTTP services |
| `permissions/` | users, groups, modes, umask, sudo, ACLs |
| `storage/` | files, links, finding things, disk use |
| `text/` | logs and data: grep, awk, sort, CSV |
| `mysteries/` | detective cases: follow the clues through files, logs and an HTTP service |
| `git/` | everyday git trouble: branches, history, remotes, conflicts |
| `web/` | nginx, TLS certificates, HTTP |
| `databases/` | Postgres access and config |
| `containers/` | images, compose stacks, container networking (stack labs) |

More topic folders appear as labs are built (see the topic list in [_foundation/README.md](_foundation/README.md#topics)).

## Writing a lab

See [_foundation/AUTHORING.md](_foundation/AUTHORING.md): four scripts and a README, proven by `make lab-verify NAME=<name>`.

## License

[MIT](LICENSE).
