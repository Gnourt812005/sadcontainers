# Timed lab session: show the time left in the prompt.
# LAB_DEADLINE (unix time) and LAB_NAME are passed in by the labs TUI.
if [ -n "${LAB_DEADLINE:-}" ] && [ -n "${BASH_VERSION:-}" ]; then
  __lab_prompt() {
    # Keep the distro prompt (set later by ~/.bashrc) and prefix the timer.
    [ -z "${__lab_ps1+x}" ] && __lab_ps1=$PS1
    local left=$(( LAB_DEADLINE - $(date +%s) ))
    [ "$left" -lt 0 ] && left=0
    PS1="\[\e[1;33m\][${LAB_NAME} $(printf '%02d:%02d' $((left / 60)) $((left % 60))) left]\[\e[0m\] ${__lab_ps1}"
  }
  PROMPT_COMMAND=__lab_prompt
  echo "Timed lab: the prompt shows the time left."
fi
