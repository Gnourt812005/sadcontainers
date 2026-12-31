# Roadmap: ship SadContainers as one binary

**Goal:** a user downloads `sadcontainers`, runs it and plays. No clone, no Go, no make.
Podman and `podman-compose` are still required.

**Not doing (yet):** hiding solutions from a determined user (the repo is public), macOS, distro packages, online progress sync.

One milestone at a time. It's done when its **Done when** passes.

| # | Milestone | You learn | Status |
|---|---|---|---|
| 0 | Prove labs run on a CI runner | GitHub Actions basics | todo |
| 1 | New Go layout | modules, `cmd/` and `internal/` | todo |
| 2 | Self-contained binary | `go:embed` | todo |
| 3 | Command line without make | CLI design, XDG folders | todo |
| 4 | Checks on every PR | CI jobs, caching, linters | todo |
| 5 | Release on a tag | GoReleaser, versioning | todo |
| 6 | Nightly verify of all labs | matrix jobs, schedules | todo |

---

## M0: prove labs run on a CI runner

First, because it's the biggest unknown: systemd containers under rootless Podman may behave differently on GitHub's machines.

**New:** a *workflow* is a YAML file in `.github/workflows/`. It holds *jobs*, each on a fresh VM (*runner*), made of *steps*.

**Do**
- `.github/workflows/spike.yml`, triggered by `workflow_dispatch` (a manual "Run" button, shown once the file is on the default branch).
- On `ubuntu-24.04`: print `podman version` and `podman info`, install `podman-compose`.
- Run `make lab-verify NAME=log-hog` (box lab) and `NAME=service-stays-down-after-crash` (stack lab).

**Watch for**
- The runner's Podman and `podman-compose` may be older than yours. Print both versions and pin `podman-compose`.
- systemd needs cgroup v2 and a user session. If boot hangs, look at `podman logs lab-<name>`; `loginctl enable-linger` is a common fix.
- Set `timeout-minutes`, so a hung lab doesn't run for hours.

**Done when:** both labs print `✅ VERIFIED` in the Actions log.
**If it can't work:** M1–M3 and M5 still stand. M4 drops lab verification, and M6 needs another kind of runner.

---

## M1: new Go layout

The module sits in `_foundation/tui/`, but `embed` can only include files at or below its own folder.

**Do**
```
go.mod                  # module github.com/Gnourt812005/sadcontainers
cmd/sadcontainers/      # main.go: parse commands
internal/tui/           # the current TUI code and its tests
```
- Move with `git mv` to keep history.
- Update `make tui`, `.gitignore` and the layout section of both READMEs.

**Watch for:** `go test ./...` skips folders starting with `_`, so keep no Go code under `_foundation/`.

**Done when:** `go test ./...` passes and `make tui` plays a lab as before.

---

## M2: self-contained binary

**New:** `//go:embed` copies files into the binary at build time; you read them as an `fs.FS`.

**Do**
- `assets.go` at the repo root: `//go:embed all:labs all:_foundation/base all:_foundation/tools`
- At startup, unpack to `~/.cache/sadcontainers/<version>/`, keeping the same tree. `lab.sh` finds the repo from its own location, so it works unchanged.
- Keep a `--root DIR` flag that uses a checkout instead, for writing labs.

**Watch for**
- **File modes are lost.** `lab.sh` and several files inside labs (`build.sh`, `publish.sh`, `api.py` and others) are executable, and some end up inside images. Keep a list of executable paths, restore `0755` from it, and write a test that fails when the list and the checkout differ.
- Without `all:`, files such as `.keep` and `.gitkeep` are left out.
- Unpack to a temp folder, then rename, so Ctrl-C never leaves half a tree.
- With version `dev`, always unpack again, or you'll debug stale labs.

**Done when**
```bash
go build -o /tmp/sc ./cmd/sadcontainers
cd /tmp && ./sc        # lists all labs; a box lab and a stack lab both play
```

---

## M3: command line without make

**Do**
- Subcommands: no argument (TUI), `list`, `play NAME`, `check NAME`, `down`, `clean`, `doctor`, `version`. The standard `flag` package is enough.
- `doctor`: check `podman`, `podman-compose`, `bash`, cgroup v2; say how to fix each.
- Progress goes to `$XDG_DATA_HOME/sadcontainers/progress.json` (default `~/.local/share/…`). Import the old `_foundation/progress.json` once, if present.

**Watch for:** `lab.sh` and the lab shell print `make …` hints. Make the command name a variable (e.g. `LAB_CLI`).

**Done when:** from an empty folder, `doctor` passes, `play log-hog` works, and progress survives `rm -rf ~/.cache/sadcontainers`.

---

## M4: checks on every PR

**Do:** `.github/workflows/ci.yml` on `pull_request` and pushes to the main branch.
- `lint`: `golangci-lint` (same version as shorty) and `shellcheck` (finds bugs in shell scripts). Locally, put both in `.bin/` with a `make tools` target.
- `test`: `go test ./...` and `go build ./...`.
- `labs`: verify only the changed labs. Get them from `git diff --name-only` against the base branch (needs `fetch-depth: 0`). If `_foundation/base` or `tools` changed, verify a few sample labs.

**Watch for**
- The first `shellcheck` run will report a lot. Start with `--severity=warning`.
- Pin actions to a version and set `permissions: contents: read`.

**Done when:** a PR that breaks one lab's `check.sh` fails CI, and the fix turns it green.

---

## M5: release on a tag

**New:** [GoReleaser](https://goreleaser.com) builds all platforms, makes checksums and creates the GitHub Release from one config file.

**Do**
- `.goreleaser.yaml`: `linux/amd64` and `linux/arm64`, `CGO_ENABLED=0`, version set with `-ldflags -X main.version=…`.
- `.github/workflows/release.yml` on tags `v*`, with `permissions: contents: write`.
- `install.sh`: detect the CPU, download, **verify the checksum**, install to `~/.local/bin`. No sudo.
- README: install steps first, clone steps for authors.

**Watch for**
- Test locally first: `goreleaser release --snapshot --clean` publishes nothing.
- Run the tests before releasing.
- arm64 binaries build fine, but the labs are untested on arm64. Say so in the README.

**Done when:** tag `v0.1.0`, then on a clean user account or VM with only Podman: run the install line and solve one lab.

---

## M6: nightly verify of all labs

**Do**
- `nightly.yml` on `schedule` and `workflow_dispatch`.
- A *matrix* runs copies of a job in parallel: split the labs into about 10 shards.
- Each shard verifies its labs one by one, keeps going after a failure and lists the failures at the end.
- Set `fail-fast: false`.

**Watch for**
- Disk space on runners: don't set `LAB_KEEP_IMAGES`.
- Docker Hub rate limits and apt mirrors cause false failures. Retry once.
- GitHub pauses scheduled workflows on public repos after 60 days without activity.

**Done when:** a full run finishes and its summary shows which labs fail, if any.
