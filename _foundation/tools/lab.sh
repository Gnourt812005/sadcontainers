#!/usr/bin/env bash
# Run labs. Two runtimes:
#   box:   one systemd container named lab-<name>; you get a shell inside it.
#   stack: the lab folder has a compose.yaml; its services run as compose project
#          lab-<name>, and you get a shell on the host in a copy of the lab's files
#          (~/.cache/platform-engineer-labs/<name>/), scripts and README left out.
#
#   lab.sh start  NAME   build, boot, break, open a shell
#   lab.sh up     NAME   build, boot, break (no shell; used by the TUI)
#   lab.sh shell  NAME   open another shell in the running lab
#   lab.sh timer  NAME SECONDS   end the learner's shell after SECONDS (used by the TUI)
#   lab.sh rm     NAME   remove this lab's containers and images (LAB_KEEP_IMAGES=1 keeps images)
#   lab.sh check  NAME   run the lab's check.sh (exit 0 = solved)
#   lab.sh reset  NAME   destroy and start fresh
#   lab.sh verify NAME   for authors: break → check must FAIL → solution → check must PASS
#   lab.sh down          remove every lab container and lab image (only ours, found by label)
#   lab.sh clean [--all] down + the shared base images; --all: + pulled images only labs use
#   lab.sh list [TAG]    list labs, optionally only those with TAG
#
# Timed sessions: if LAB_DEADLINE (unix time) is set, "shell" passes it into the
# lab, where /etc/profile.d/lab-timer.sh shows a countdown in the prompt.
#
# Scripts run via stdin (podman exec -i … bash -s < file), so break.sh,
# check.sh and solution.sh are never copied into the container to peek at.
# Stack labs run them on the host, in the work copy, with LAB_PROJECT set.
# Every stack container must carry LABEL below (compose "labels:"), so cleanup
# only ever touches lab containers.
set -euo pipefail

# This script lives in _foundation/tools/; labs live in labs/<topic>/<name>/.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)" # the repo
LABS_DIR="$ROOT_DIR/labs"                                       # labs/<topic>/<name>/
BASE_DIR="$ROOT_DIR/_foundation/base"
BASE_IMAGE="localhost/labs-base:1"
LABEL="io.github.platform-engineer.labs=1"
# Every image we build carries $LABEL; a lab's own images also carry
# $LAB_KEY=<name>, so "rm" can delete exactly that lab's images. The shared
# bases (labs-base and its flavors like labs-base-pg) stay until "clean".
LAB_KEY="io.github.platform-engineer.lab"
SHARED_RE='^localhost/labs-base(-[a-z]+)?:1$'

WORK_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/platform-engineer-labs"

die() { echo "error: $*" >&2; exit 1; }

is_stack() { [[ -f "$(lab_dir "$1")/compose.yaml" ]]; }
work_dir() { echo "$WORK_ROOT/$1"; }
# podman-compose for project lab-<name>, run from the lab's work copy.
compose() { local name=$1; shift; (cd "$(work_dir "$name")" && podman-compose -p "lab-$name" "$@"); }
# Run a lab script for a stack lab: on the host, in the work copy.
stack_script() {
  local name=$1 file=$2
  (cd "$(work_dir "$name")" && LAB_PROJECT="lab-$name" bash -s < "$file")
}

# Find labs/<topic>/<name>/ for a lab name, e.g. log-hog → labs/processes/log-hog.
lab_dir() {
  local hits=("$LABS_DIR"/*/"$1"/break.sh)
  [[ -f "${hits[0]}" ]] || die "no lab named '$1' (try: make list)"
  dirname "${hits[0]}"
}

# Build the base, plus any flavor the lab names (FROM localhost/labs-base-<f>:1,
# built from base/<f>/): a heavy package set stored once, shared by many labs.
build_bases() {
  local dir=$1 f
  podman build -q --label "$LABEL" -t "$BASE_IMAGE" "$BASE_DIR" >/dev/null
  for f in $(grep -rhoE 'localhost/labs-base-[a-z]+:1' "$dir" | sort -u); do
    f=${f#localhost/labs-base-}; f=${f%:1}
    [[ -f $BASE_DIR/$f/Containerfile ]] || die "no base flavor '$f' ($BASE_DIR/$f/Containerfile)"
    podman build -q --label "$LABEL" -t "localhost/labs-base-$f:1" "$BASE_DIR/$f" >/dev/null
  done
}

build() {
  local name=$1 dir=$2
  build_bases "$dir"
  # A lab may add packages with its own Containerfile (FROM the base image).
  if [[ -f "$dir/Containerfile" ]]; then
    podman build -q --label "$LABEL" --label "$LAB_KEY=$name" -t "localhost/lab-$name" "$dir" >/dev/null
    echo "localhost/lab-$name"
  else
    echo "$BASE_IMAGE"
  fi
}

# Compose volumes of one project, or of every lab-* project. "down -v" misses
# volumes no service mounts, and a leftover would leak old data into a replay.
stack_volumes_rm() {
  local vols
  vols=$(podman volume ls -q --filter "label=io.podman.compose.project${1:+=${1}}" | grep '^lab-' || true)
  [[ -z $vols ]] || podman volume rm $vols >/dev/null 2>&1 || true
}

stack_rm() {
  local name=$1 ids
  if [[ -f "$(work_dir "$name")/compose.yaml" ]]; then
    compose "$name" down -v -t 0 >/dev/null 2>&1 || true
  fi
  # Belt and braces: anything left in this project that carries our label.
  ids=$(podman ps -aq --filter "label=$LABEL" --filter "label=io.podman.compose.project=lab-$name")
  [[ -z $ids ]] || podman rm -f -t 0 $ids >/dev/null
  stack_volumes_rm "lab-$name"
  rm -rf -- "$(work_dir "$name")"
}

stack_boot() {
  local name=$1 dir out ids bad
  dir=$(lab_dir "$name")
  stack_rm "$name"
  build_bases "$dir"
  # The learner's copy: everything except what would give the fix away.
  mkdir -p "$(work_dir "$name")"
  tar -C "$dir" --exclude=README.md --exclude=break.sh --exclude=check.sh \
    --exclude=solution.sh -cf - . | tar -C "$(work_dir "$name")" -xf -
  if ! out=$(compose "$name" --podman-build-args "--label $LABEL --label $LAB_KEY=$name" up -d --build 2>&1); then
    echo "$out" >&2; die "compose up failed for $name"
  fi
  # Refuse to run a stack whose containers would escape "lab-down".
  ids=$(podman ps -aq --filter "label=io.podman.compose.project=lab-$name")
  bad=$(podman ps -aq --filter "label=io.podman.compose.project=lab-$name" --filter "label=$LABEL" | sort | comm -23 <(sort <<<"$ids") -)
  if [[ -n $bad ]]; then stack_rm "$name"; die "every service in compose.yaml needs labels: [\"$LABEL\"]"; fi
  if ! out=$(stack_script "$name" "$dir/break.sh" 2>&1); then
    echo "$out" >&2; die "break.sh failed for $name"
  fi
}

# ---- images ----

# "ref id" lines for our images: tagged ones by name, untagged by id.
image_refs() {
  podman images "$@" --format '{{.Repository}}:{{.Tag}} {{.ID}}' |
    awk '{ print ($1 == "<none>:<none>" ? $2 : $1) }' | sort -u
}

# Images one lab built: by build label, by podman-compose's lab-<name>_<svc>
# naming, or a localhost tag its own files name (e.g. one break.sh builds).
lab_images() {
  local name=$1 dir ref
  dir=$(lab_dir "$name")
  image_refs --filter "label=$LAB_KEY=$name"
  # image_refs | grep '^localhost/' | grep -Ev "$SHARED_RE" | while read -r ref; do
  image_refs |
    awk -v shared="$SHARED_RE" '$0 ~ /^localhost\// && $0 !~ shared' |
    while read -r ref; do
    if [[ $ref == "localhost/lab-$name:"* || $ref == "localhost/lab-${name}_"* ]] ||
      grep -rqF -- "${ref#localhost/}" "$dir"; then echo "$ref"; fi
  done
}

# Images any lab built (everything lab_images would find, for every lab).
all_lab_images() {
  local ref
  image_refs --filter "label=$LAB_KEY"
  image_refs |
    awk -v shared="$SHARED_RE" '$0 ~ /^localhost\// && $0 !~ shared' |
    while read -r ref; do
    if [[ $ref == localhost/lab-* ]] ||
      grep -rqF -- "${ref#localhost/}" "$LABS_DIR"; then echo "$ref"; fi
  done
}

# Remove images read on stdin; one at a time, so one in use doesn't stop the rest.
# No -f: an image a container still uses is kept.
rmi_all() {
  local ref n=0
  while read -r ref; do
    [[ -n $ref ]] && podman rmi "$ref" >/dev/null 2>&1 && n=$((n + 1))
  done < <(sort -u)
  # Old layers our rebuilds left untagged.
  podman image prune -f --filter "label=$LABEL" >/dev/null 2>&1 || true
  echo "$n"
}

boot() {
  local name=$1 dir image
  if is_stack "$name"; then stack_boot "$name"; return; fi
  dir=$(lab_dir "$name")
  image=$(build "$name" "$dir")
  podman rm -f -t 0 "lab-$name" >/dev/null 2>&1 || true
  podman run -d --name "lab-$name" --hostname "$name" --label "$LABEL" \
    --systemd=always "$image" >/dev/null
  # Wait for systemd to finish booting; "degraded" is fine for a lab.
  podman exec "lab-$name" systemctl is-system-running --wait >/dev/null 2>&1 || true
  # Hide break.sh output: errors it triggers on purpose would be hints.
  # Show it only if break.sh itself fails, so authors can debug it.
  local out
  if ! out=$(podman exec -i "lab-$name" bash -s < "$dir/break.sh" 2>&1); then
    echo "$out" >&2; die "break.sh failed for $name"
  fi
}

run_check() {
  local name=$1
  if is_stack "$name"; then stack_script "$name" "$(lab_dir "$name")/check.sh"; return; fi
  podman exec -i "lab-$name" bash -s < "$(lab_dir "$name")/check.sh"
}

# The in-lab "task" command shows this: the README minus its make line.
task_text() { grep -v '^Check:' "$(lab_dir "$1")/README.md"; echo; echo "Run 'check' when you think it's fixed."; }

# One shell session in the lab; returns the shell's exit code (42 = the learner
# typed "check", 43 = "giveup"; see base/lab-shell.sh).
shell_once() {
  local name=$1 env
  env=(LAB_NAME="$name" LAB_MODE="${LAB_MODE:-make}" LAB_LAST_CHECK="${LAB_LAST_CHECK:-}")
  [[ -n ${LAB_DEADLINE:-} ]] && env+=(LAB_DEADLINE="$LAB_DEADLINE")
  if is_stack "$name"; then
    # A host shell in the work copy. The rc file records the PID for "timer",
    # shows the countdown and adds the lab commands.
    task_text "$name" > "$WORK_ROOT/.$name.task"
    (cd "$(work_dir "$name")" && env "${env[@]}" LAB_TASK="$WORK_ROOT/.$name.task" \
      LAB_PIDFILE="$WORK_ROOT/.$name.pid" LAB_PROJECT="lab-$name" \
      bash --rcfile "$BASE_DIR/stack-rc.sh" -i)
    return
  fi
  # Install the shell helpers and the task text fresh each time, so changes
  # to them need no image rebuild.
  podman exec -i "lab-$name" sh -c 'cat > /etc/profile.d/lab-timer.sh' < "$BASE_DIR/lab-timer.sh"
  podman exec -i "lab-$name" sh -c 'cat > /etc/profile.d/lab-shell.sh' < "$BASE_DIR/lab-shell.sh"
  task_text "$name" | podman exec -i "lab-$name" sh -c 'mkdir -p /run/lab && cat > /run/lab/task && chmod 644 /run/lab/task'
  local flags=(-e LAB_TASK=/run/lab/task) kv
  for kv in "${env[@]}"; do flags+=(-e "$kv"); done
  # Record the shell's PID first ("exec" keeps the PID), so "timer" can end it.
  podman exec -it -u learner -w /home/learner "${flags[@]}" "lab-$name" \
    bash -c 'echo $$ > /tmp/.lab-shell.pid; exec bash -l'
}

# The TUI (LAB_MODE=tui) handles check/giveup itself; from make, loop here:
# "check" checks on the host and reopens the shell until it passes.
shell() {
  local name=$1 rc out
  if [[ ${LAB_MODE:-} == tui ]]; then shell_once "$name"; return; fi
  while :; do
    rc=0; shell_once "$name" || rc=$?
    case $rc in
      42)
        if out=$(run_check "$name" 2>&1); then
          echo "$out"; echo "✅ PASS: $name solved"; return 0
        fi
        LAB_LAST_CHECK=$(tail -n 1 <<<"$out")
        export LAB_LAST_CHECK ;;
      43)
        "$0" rm "$name"; echo "Gave up: $name removed. 'make lab NAME=$name' starts it fresh."; return 0 ;;
      *)
        echo "Left $name running. Back in: make lab-shell NAME=$name · check: make lab-check NAME=$name"
        return 0 ;;
    esac
  done
}

cmd=${1:-}; name=${2:-}
case "$cmd" in
  start|reset)
    [[ -n $name ]] || die "usage: $0 $cmd NAME"
    boot "$name"
    echo; cat "$(lab_dir "$name")/README.md"; echo
    if is_stack "$name"; then
      echo ">>> A shell on your host, in a copy of the lab's files. Type 'help' for lab commands (task, check, giveup)."
    else
      echo ">>> You are 'learner' (sudo works). Type 'help' in the lab for lab commands (task, check, giveup)."
    fi
    shell "$name" ;;
  up)
    [[ -n $name ]] || die "usage: $0 up NAME"
    boot "$name" ;;
  shell)
    [[ -n $name ]] || die "usage: $0 shell NAME"
    shell "$name" ;;
  timer)
    secs=${3:-}
    [[ -n $name && $secs =~ ^[0-9]+$ ]] || die "usage: $0 timer NAME SECONDS"
    # Runs detached inside the lab. SIGHUP makes the shell exit cleanly, so the
    # terminal is handed back in a sane state (killing the podman client might not).
    if is_stack "$name"; then
      setsid -f sh -c "sleep $secs; kill -HUP \$(cat '$WORK_ROOT/.$name.pid') 2>/dev/null" </dev/null >/dev/null 2>&1
    else
      podman exec -d "lab-$name" sh -c "sleep $secs; kill -HUP \$(cat /tmp/.lab-shell.pid) 2>/dev/null" >/dev/null
    fi ;;
  rm)
    [[ -n $name ]] || die "usage: $0 rm NAME"
    if is_stack "$name"; then stack_rm "$name"; else podman rm -f -t 0 "lab-$name" >/dev/null 2>&1 || true; fi
    # Its images too (LAB_KEEP_IMAGES=1 keeps them for a quick restart).
    [[ -n ${LAB_KEEP_IMAGES:-} ]] || lab_images "$name" | rmi_all >/dev/null ;;
  check)
    [[ -n $name ]] || die "usage: $0 check NAME"
    if run_check "$name"; then echo "✅ PASS: $name solved"; else echo "❌ FAIL: not solved yet"; exit 1; fi ;;
  verify)
    [[ -n $name ]] || die "usage: $0 verify NAME"
    dir=$(lab_dir "$name")
    for f in README.md break.sh check.sh solution.sh; do [[ -f $dir/$f ]] || die "missing $f"; done
    boot "$name"
    if run_check "$name" >/dev/null 2>&1; then die "check PASSES on the broken lab: break.sh or check.sh is wrong"; fi
    echo "ok: check fails while broken"
    if is_stack "$name"; then stack_script "$name" "$dir/solution.sh"
    else podman exec -i "lab-$name" bash -s < "$dir/solution.sh"; fi
    run_check "$name" || die "check FAILS after solution.sh"
    echo "ok: check passes after solution"
    "$0" rm "$name"
    echo "✅ VERIFIED: $name" ;;
  down|clean)
    ids=$(podman ps -aq --filter "label=$LABEL")
    [[ -z $ids ]] || podman rm -f -t 0 $ids >/dev/null
    # Stack labs also leave compose networks named lab-<name>_*; remove only those.
    nets=$(podman network ls -q --filter "label=io.podman.compose.project" | grep '^lab-' || true)
    [[ -z $nets ]] || podman network rm -f $nets >/dev/null
    stack_volumes_rm
    rm -rf -- "$WORK_ROOT"
    echo "removed $(wc -w <<<"$ids") lab container(s)"
    if [[ $cmd == down ]]; then
      echo "removed $(all_lab_images | rmi_all) lab image(s); kept the shared bases (make lab-clean removes them)"
    else
      # clean: also the shared bases, and with --all the images labs pull
      # (FROM/image: lines in the labs). rmi without -f keeps any image a
      # container still uses.
      n=$( { all_lab_images; image_refs --filter "label=$LABEL"; } | rmi_all)
      echo "removed $n lab image(s), shared bases included"
      if [[ $name == --all ]]; then
        pulled=$(grep -rhoE '^\s*(FROM|image:)\s+[a-z0-9.-]+\.[a-z]+/\S+' --include='Containerfile*' --include=compose.yaml "$ROOT_DIR" |
          awk '{print $2}' | sort -u)
        echo "removed $(rmi_all <<<"$pulled") pulled image(s) the labs use"
      fi
    fi ;;
  list)
    # Usage: list [TAG]. Reads the README's "**Level:** … · **Time:** … · **Tags:** …" line.
    tag=${2:-}
    for f in "$LABS_DIR"/*/*/break.sh; do
      [[ -f $f ]] || continue
      d=$(dirname "$f")
      meta=$(grep -m1 '^\*\*Level:\*\*' "$d/README.md" | sed 's/\*\*//g')
      field() { sed -n "s/.*$1: \([^·]*\).*/\1/p" <<<"$meta" | sed 's/ *$//'; }
      level=$(field Level); tags=$(field Tags)
      # Exact match on the comma list, so "linux" doesn't match "linux-bash".
      if [[ -n $tag && ",${tags//, /,}," != *",$tag,"* ]]; then continue; fi
      printf '  %-11s %-18s %-7s %s\n' "$(basename "$(dirname "$d")")" "$(basename "$d")" "$level" "$tags"
    done ;;
  *) sed -n '2,12p' "$0"; exit 2 ;;
esac
