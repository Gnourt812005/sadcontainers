# rc file for stack labs' host shell (lab.sh shell). Loads the user's bashrc,
# records this shell's PID for the timer, shows the countdown and adds the
# lab commands (help, task, check, giveup).
[[ -f ~/.bashrc ]] && source ~/.bashrc
echo $$ > "$LAB_PIDFILE"
source "$(dirname "${BASH_SOURCE[0]}")/lab-timer.sh"
echo "Stack lab: you are on your host in $PWD; the lab's services run as compose project $LAB_PROJECT."
source "$(dirname "${BASH_SOURCE[0]}")/lab-shell.sh"
