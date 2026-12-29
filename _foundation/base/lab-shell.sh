# In-lab commands: help, task, check, giveup. lab.sh installs this file into
# the lab each time it opens a shell (box: /etc/profile.d, stack: stack-rc.sh),
# so editing it needs no image rebuild.
#
# check and giveup cannot act from inside the lab (check.sh runs on the host),
# so they end the shell with an exit code that the caller (lab.sh or the TUI)
# acts on: 42 = check now, 43 = give up.
[ -n "${BASH_VERSION:-}" ] && [ -n "${LAB_NAME:-}" ] || return 0
LAB_TOP_PID=${LAB_TOP_PID:-$$}

__lab_top() {
  # Only the lab's own shell can end the session; a nested shell (bash, su) cannot.
  if [ "$$" != "$LAB_TOP_PID" ]; then
    echo "You are in a nested shell: type 'exit' to get back to the lab shell, then run '$1' again." >&2
    return 1
  fi
}

# `help` shadows the bash builtin; `builtin help` still works.
help() {
  local exit_does="pause: back to the menu (the timer keeps running)"
  [ "${LAB_MODE:-}" = tui ] || exit_does="leave the shell; the lab keeps running (make lab-shell NAME=$LAB_NAME)"
  cat <<EOF
Lab commands ($LAB_NAME)
  task      show the task again
  check     check your fix now; if it fails you come back here with the reason
  giveup    end this attempt
  exit      $exit_does
  help      this list (bash's own help: builtin help)

EOF
  echo "Where to start"
  if [ -n "${LAB_PROJECT:-}" ]; then # stack lab: this shell is on the host
    cat <<EOF
  podman-compose -p $LAB_PROJECT ps · podman logs <container> · podman inspect <container>
  podman exec -it <container> sh · cat compose.yaml · podman network ls
EOF
  else
    cat <<EOF
  systemctl --failed · systemctl status <unit|PID> · journalctl -u <unit> -e
  ps -ef --forest · ss -tlnp · df -h · ls -l · tail -f <file>
EOF
  fi
}

task() {
  if [ -r "${LAB_TASK:-}" ]; then cat "$LAB_TASK"; else echo "task text not found" >&2; fi
}

check() {
  __lab_top check || return
  echo "Checking from outside the lab…"
  exit 42
}

giveup() {
  __lab_top giveup || return
  local a
  read -r -p "Give up $LAB_NAME? This ends the attempt [y/N] " a
  case $a in [yY]*) exit 43 ;; esac
}

if [ -n "${LAB_LAST_CHECK:-}" ]; then
  printf '\e[1;31mNot solved yet:\e[0m %s\n' "$LAB_LAST_CHECK"
else
  echo "Lab $LAB_NAME. Type 'help' for lab commands, 'task' to see the task again."
fi
