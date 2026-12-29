// Command labs-tui browses the labs and plays them against a timer:
// pick a lab, get a shell inside it, and get checked when you exit or time runs out.
//
// Run it with "make tui" from labs/.
package main

import (
	"flag"
	"fmt"
	"os"
	"path/filepath"

	tea "charm.land/bubbletea/v2"
)

func main() {
	root := flag.String("root", ".", "path to the repo root (holds _foundation/ and labs/)")
	flag.Parse()

	if err := run(*root); err != nil {
		fmt.Fprintln(os.Stderr, "labs-tui:", err)
		os.Exit(1)
	}
}

func run(root string) error {
	root, err := filepath.Abs(root)
	if err != nil {
		return err
	}
	script := filepath.Join(root, "_foundation", "tools", "lab.sh")
	if _, err := os.Stat(script); err != nil {
		return fmt.Errorf("%s is not the repo root (no _foundation/tools/lab.sh)", root)
	}
	labs, err := Discover(filepath.Join(root, "labs"))
	if err != nil {
		return err
	}
	prog, err := LoadProgress(filepath.Join(root, "_foundation", "progress.json"))
	if err != nil {
		return err
	}
	_, err = tea.NewProgram(newModel(labs, prog, Runner{script: script})).Run()
	return err
}
