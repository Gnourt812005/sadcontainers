# Foundation

Everything that *makes* labs. Players don't need this folder.

```
_foundation/
├── base/Containerfile        # Debian 13 + real systemd + learner user; built once
├── base/{pg,mariadb,build,git}/  # shared flavors (labs-base-pg/-mariadb/-build/-git): heavy packages stored once
├── base/lab-timer.sh         # countdown in the prompt during timed sessions
├── base/lab-shell.sh         # in-lab commands: help, task, check, giveup, F2 popup
├── base/stack-rc.sh          # host shell setup for stack (compose) labs
├── tools/lab.sh              # start · up · shell · timer · check · reset · rm · verify · down · clean · list (wrapped by ../Makefile)
├── tui/                      # Go TUI (Bubble Tea): browse, filter, timed play; drives lab.sh
├── progress.json             # your history from the TUI (gitignored)
└── AUTHORING.md              # how to write a new lab
```

## How a lab runs
- **Box lab** (most): one systemd container `lab-<name>` from `labs-base` (or the lab's own `Containerfile`). `break.sh`, `check.sh` and `solution.sh` run as root inside it, via stdin.
- **Stack lab** (folder has `compose.yaml`): a compose project `lab-<name>`, started from a copy of the lab in `~/.cache/platform-engineer-labs/<name>/`. The scripts run on the host, in that copy.
- Everything the labs start or build carries the label `io.github.platform-engineer.labs=1`; `make lab-down` / `lab-clean` remove only what has it.

## Topics
A lab lives in `labs/<topic>/<name>/`. Create a topic folder only with its first lab, and add it to the table in [../README.md](../README.md).

| Topic | Covers |
|---|---|
| `processes` | processes, signals, open files, pipes, resource hogs |
| `systemd` | units, timers, journal, boot ordering |
| `permissions` | users, groups, modes, umask, sudo, ACLs |
| `networking` | ports, sockets, DNS, HTTP, firewall inside the lab |
| `storage` | disk/inode usage, log rotation, files and links |
| `web` | nginx/HTTP servers, TLS certificates |
| `databases` | Postgres, MySQL, Redis |
| `containers` | `stack` labs: compose, container networking, images |
| `git` | everyday git trouble: branches, history, remotes, conflicts |
| `text` | data tasks: logs, CSV, finding/counting |
| `mysteries` | detective cases solved with shell tools |

**Tags vs topics:** a lab lives in one topic folder and carries **tags** in its README (`**Level:** … · **Tags:** …`) for filtering: `make list TAG=systemd`.
