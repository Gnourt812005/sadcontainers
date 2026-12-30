# In-lab commands: help, task, check, giveup, and the F2 popup. lab.sh installs this file into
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
  F2        open or close the task popup (your half-typed command stays)
  task      print the task here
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

# The F2 popup: task, last check result and commands in a pager. less draws on
# the terminal's alternate screen, so closing it brings the shell back as it was.
__lab_popup() {
  local left
  # LESSKEY_CONTENT lets F2 close the popup too; versions of less that don't
  # know it ignore it, and q always works.
  local keys='#command
\eOQ quit
\e[12~ quit
\e[[B quit'
  {
    if [ -n "${LAB_DEADLINE:-}" ]; then
      left=$(( LAB_DEADLINE - $(date +%s) ))
      [ "$left" -lt 0 ] && left=0
      printf '\e[1;33m%02d:%02d left\e[0m (when you opened this)\n\n' $((left / 60)) $((left % 60))
    fi
    [ -z "${LAB_LAST_CHECK:-}" ] || printf '\e[1;31mLast check:\e[0m %s\n\n' "$LAB_LAST_CHECK"
    task
    printf '\n'
    help
  } 2>&1 | LESS='' LESSOPEN='' LESSCHARSET=utf-8 LESSKEY_CONTENT=$keys \
    less -R -P 'F2 or q = back to the shell, arrows = scroll'
}
# bind -x runs it from the prompt and keeps the typed line. Terminals send F2
# in one of three ways: xterm-like, older rxvt-like, Linux console.
if [[ $- == *i* ]]; then
  for __lab_key in '\eOQ' '\e[12~' '\e[[B'; do
    bind -x "\"$__lab_key\": __lab_popup" 2>/dev/null
  done
  unset __lab_key
fi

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
  printf '\e[1;31mNot solved yet:\e[0m %s (F2: task)\n' "$LAB_LAST_CHECK"
else
  echo "Lab $LAB_NAME. Press F2 for the task and commands (F2 again to close), or type 'help'."
fi
