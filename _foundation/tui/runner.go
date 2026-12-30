package main

import (
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"strconv"
	"strings"
	"time"
)

// Runner drives lab.sh, so the TUI and "make lab" share one engine.
type Runner struct {
	script string // path to _foundation/tools/lab.sh
}

func (r Runner) run(args ...string) (string, error) {
	out, err := exec.Command(r.script, args...).CombinedOutput()
	return strings.TrimSpace(string(out)), err
}

// Up boots the lab and applies the fault. Then it arms the in-lab timer that
// ends the learner's shell at the deadline.
func (r Runner) Up(lab Lab) (deadline time.Time, err error) {
	if out, err := r.run("up", lab.Name); err != nil {
		return time.Time{}, fmt.Errorf("%v\n%s", err, out)
	}
	deadline = time.Now().Add(lab.Time)
	secs := strconv.Itoa(int(lab.Time.Seconds()))
	if out, err := r.run("timer", lab.Name, secs); err != nil {
		return time.Time{}, fmt.Errorf("timer: %v\n%s", err, out)
	}
	return deadline, nil
}

// Exit codes of the lab shell when the learner types the in-lab commands
// (see _foundation/base/lab-shell.sh).
const (
	exitCheck  = 42
	exitGiveUp = 43
)

// Shell builds the interactive shell command; the TUI hands it the terminal.
// The in-lab timer normally ends the shell at the deadline; ctx is the backup
// (CommandContext kills the process if ctx expires first). lastCheck, if set,
// is shown when the shell opens (the reason the last check failed).
func (r Runner) Shell(ctx context.Context, lab Lab, deadline time.Time, lastCheck string) *exec.Cmd {
	cmd := exec.CommandContext(ctx, r.script, "shell", lab.Name)
	cmd.Env = append(os.Environ(),
		"LAB_DEADLINE="+strconv.FormatInt(deadline.Unix(), 10),
		"LAB_MODE=tui", // lab.sh leaves check/giveup to us
		"LAB_LAST_CHECK="+lastCheck)
	return cmd
}

// exitCode reads the shell's exit status from ExecProcess's error.
func exitCode(err error) int {
	var ee *exec.ExitError
	if errors.As(err, &ee) {
		return ee.ExitCode()
	}
	return 0
}

// Check runs check.sh. ok=false with a nil error means "not solved yet";
// the output carries check.sh's one-line reason (or, when solved, its epilogue).
func (r Runner) Check(lab Lab) (ok bool, reason string) {
	out, err := r.run("check", lab.Name)
	// lab.sh prints check.sh's reason, then its own PASS/FAIL line: keep the reason.
	lines := strings.Split(out, "\n")
	if len(lines) > 1 {
		sep := " "
		if err == nil {
			sep = "\n" // a solved mystery prints an epilogue: keep its lines
		}
		reason = strings.Join(lines[:len(lines)-1], sep)
	}
	return err == nil, reason
}

func (r Runner) Remove(lab Lab) {
	_, _ = r.run("rm", lab.Name) // best effort: nothing useful to do on failure
}
