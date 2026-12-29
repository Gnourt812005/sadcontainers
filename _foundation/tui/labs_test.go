package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	tea "charm.land/bubbletea/v2"
)

func writeLab(t *testing.T, root, topic, name, readme string) {
	t.Helper()
	dir := filepath.Join(root, topic, name)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	for f, body := range map[string]string{"README.md": readme, "break.sh": "#!/bin/sh\n"} {
		if err := os.WriteFile(filepath.Join(dir, f), []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
}

func TestDiscover(t *testing.T) {
	root := t.TempDir()
	writeLab(t, root, "systemd", "b-lab", "# b-lab: second\n\n**Level:** Medium · **Tags:** systemd\n\nDo B.\n")
	writeLab(t, root, "processes", "a-lab", "# a-lab: first one\n\n**Level:** Easy · **Time:** 10m · **Tags:** linux-bash, bash\n\nFix A.\n\nCheck: `make lab-check NAME=a-lab`\n")
	writeLab(t, root, "_foundation", "not-a-lab", "# x: y\n") // underscore folders are skipped

	labs, err := Discover(root)
	if err != nil {
		t.Fatal(err)
	}
	if len(labs) != 2 {
		t.Fatalf("got %d labs, want 2", len(labs))
	}
	a, b := labs[0], labs[1] // sorted by topic: processes < systemd
	if a.Name != "a-lab" || a.Topic != "processes" || a.Title != "first one" || a.Level != "Easy" {
		t.Errorf("a-lab parsed wrong: %+v", a)
	}
	if a.Time != 10*time.Minute {
		t.Errorf("a-lab time = %v, want 10m", a.Time)
	}
	if a.Task != "Fix A." {
		t.Errorf("a-lab task = %q (the Check: line must be dropped)", a.Task)
	}
	if b.Time != 30*time.Minute {
		t.Errorf("b-lab has no Time field: want Medium default 30m, got %v", b.Time)
	}
}

func TestTagsAndSearch(t *testing.T) {
	l := Lab{Name: "log-hog", Title: "a log that grows", Topic: "processes", Tags: []string{"linux-bash", "bash"}}
	if l.HasTag("linux") {
		t.Error(`"linux" must not match "linux-bash"`)
	}
	if !l.HasTag("bash") {
		t.Error(`"bash" should match`)
	}
	for q, want := range map[string]bool{"": true, "HOG": true, "processes": true, "linux-b": true, "nginx": false} {
		if got := l.Matches(q); got != want {
			t.Errorf("Matches(%q) = %v, want %v", q, got, want)
		}
	}
}

func TestProgress(t *testing.T) {
	path := filepath.Join(t.TempDir(), "progress.json")
	p, err := LoadProgress(path) // missing file = empty progress
	if err != nil {
		t.Fatal(err)
	}
	_ = p.Finish("x", "timeout", 0)
	_ = p.Finish("x", "passed", 5*time.Minute)
	_ = p.Finish("x", "passed", 7*time.Minute) // slower: best stays 5m

	p2, err := LoadProgress(path)
	if err != nil {
		t.Fatal(err)
	}
	r := p2.Get("x")
	if r.Attempts != 3 || !r.Solved || r.Best != 5*time.Minute || r.Last != "passed" {
		t.Errorf("reloaded record wrong: %+v", r)
	}
}

func TestReflow(t *testing.T) {
	in := "one\ntwo\n\n- a\n- b\n\n    code\n    more"
	want := "one two\n\n- a\n- b\n\n    code\n    more"
	if got := reflow(in); got != want {
		t.Fatalf("reflow:\n%q\nwant\n%q", got, want)
	}
}

func TestScrollKeepsCursorOnScreen(t *testing.T) {
	var labs []Lab
	for i := range 50 {
		labs = append(labs, Lab{Name: fmt.Sprintf("lab-%02d", i), Topic: "t", Level: "Easy"})
	}
	p, _ := LoadProgress(t.TempDir() + "/p.json")
	m := newModel(labs, p, Runner{})
	m.height = 30
	rows := m.tableRows()
	for _, c := range []int{0, 49, 20, 99, -5} {
		m.cursor = c
		m.scroll()
		if m.cursor < 0 || m.cursor > 49 || m.cursor < m.offset || m.cursor >= m.offset+rows {
			t.Fatalf("cursor %d -> cursor %d offset %d rows %d", c, m.cursor, m.offset, rows)
		}
	}
}

// "check" typed in the lab (exit 42) checks, and a failed check goes straight
// back to the shell; "giveup" (exit 43) ends the attempt.
func TestInLabCommands(t *testing.T) {
	p, _ := LoadProgress(t.TempDir() + "/p.json")
	m := newModel([]Lab{{Name: "x", Topic: "t", Level: "Easy", Time: time.Minute}}, p, Runner{})
	m.cur, m.started, m.deadline = m.labs[0], time.Now(), time.Now().Add(time.Minute)

	next, _ := m.Update(shellDoneMsg{code: exitCheck})
	m = next.(model)
	if m.scr != scrChecking || !m.fromShell {
		t.Fatalf("after check: scr=%v fromShell=%v", m.scr, m.fromShell)
	}
	next, _ = m.Update(checkedMsg{ok: false, reason: "still broken"})
	m = next.(model)
	if m.scr != scrShell || m.reason != "still broken" {
		t.Fatalf("after failed check: scr=%v reason=%q", m.scr, m.reason)
	}
	next, _ = m.Update(shellDoneMsg{code: exitGiveUp})
	if m = next.(model); m.scr != scrResult || m.outcome != "gave-up" {
		t.Fatalf("after giveup: scr=%v outcome=%q", m.scr, m.outcome)
	}
}

// A task longer than the card can be scrolled to its last line, the layout
// keeps its height, and selecting another lab starts from the top again.
func TestTaskScroll(t *testing.T) {
	var task []string
	for i := range 40 {
		task = append(task, fmt.Sprintf("- step %02d", i))
	}
	p, _ := LoadProgress(t.TempDir() + "/p.json")
	long := strings.Join(task, "\n")
	m := newModel([]Lab{{Name: "a", Topic: "t", Level: "Easy", Task: long}, {Name: "b", Topic: "t", Level: "Easy", Task: long}}, p, Runner{})
	send := func(msg tea.Msg) {
		next, _ := m.Update(msg)
		m = next.(model)
	}
	for _, h := range []int{21, 30, 60} {
		send(tea.WindowSizeMsg{Width: 100, Height: h})
		for range 50 {
			send(tea.KeyPressMsg{Code: 'j', ShiftedCode: 'J', Text: "J", Mod: tea.ModShift})
		}
		s := m.listView()
		if !strings.Contains(s, "step 39") || strings.Contains(s, "step 00") {
			t.Fatalf("height %d: not scrolled to the end:\n%s", h, s)
		}
		if got := strings.Count(s, "\n") + 1; got != h {
			t.Fatalf("height %d: view is %d lines", h, got)
		}
	}
	send(tea.KeyPressMsg{Code: tea.KeyDown})
	if m.cursor != 1 || m.taskOff != 0 {
		t.Fatalf("after moving: cursor %d taskOff %d", m.cursor, m.taskOff)
	}
}
