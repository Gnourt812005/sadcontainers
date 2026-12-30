package main

import (
	"context"
	"os"
	"path/filepath"
	"sort"
	"time"

	"charm.land/bubbles/v2/spinner"
	"charm.land/bubbles/v2/textinput"
	"charm.land/bubbles/v2/viewport"
	tea "charm.land/bubbletea/v2"
)

// The TUI is a small state machine:
//
//	list ─enter→ booting ─→ (shell) ─exit early→ menu ─c→ checking ─→ result
//	                           └──── time up ────────────→ checking
type screen int

const (
	scrList screen = iota
	scrBooting
	scrShell // the shell owns the terminal; Bubble Tea is paused
	scrMenu
	scrChecking
	scrResult
	scrSolution
)

var (
	statusNames = []string{"any", "unsolved", "solved"}
	levelNames  = []string{"any", "Easy", "Medium", "Hard"}
)

// Messages that background work sends back to Update.
type (
	bootedMsg struct {
		deadline time.Time
		err      error
	}
	shellDoneMsg struct{ code int } // the shell's exit code
	checkedMsg   struct {
		ok     bool
		reason string
	}
	tickMsg struct{}
)

type model struct {
	labs   []Lab
	tags   []string // every tag in use, for the tag filter
	topics []string // every topic folder, for the sidebar
	prog   *Progress
	run    Runner
	width  int
	height int

	// list screen
	cursor   int
	offset   int    // first table row on screen
	taskOff  int    // first task line shown in the detail card
	taskLab  string // the lab taskOff belongs to
	topicIdx int    // 0 = all, else topics[topicIdx-1]
	search   textinput.Model
	typing   bool
	tagIdx   int // 0 = any, else tags[tagIdx-1]
	status   int // index into statusNames
	level    int // index into levelNames
	flash    string

	// current session
	scr         screen
	cur         Lab
	started     time.Time
	deadline    time.Time
	cancelShell context.CancelFunc
	fromShell   bool   // this check was asked for by "check" inside the lab
	outcome     string // passed | failed | timeout | gave-up
	reason      string
	took        time.Duration
	spin        spinner.Model  // shown while booting and checking
	sol         viewport.Model // scrollable reference solution
}

func newModel(labs []Lab, prog *Progress, run Runner) model {
	seen := map[string]bool{}
	var tags, topics []string
	for _, l := range labs {
		if !seen["topic:"+l.Topic] {
			seen["topic:"+l.Topic] = true
			topics = append(topics, l.Topic)
		}
		for _, t := range l.Tags {
			if !seen[t] {
				seen[t] = true
				tags = append(tags, t)
			}
		}
	}
	sort.Strings(tags)
	sort.Strings(topics)
	ti := textinput.New()
	ti.Prompt = "/ "
	ti.Placeholder = "search name, title, topic, tag"
	sp := spinner.New(spinner.WithSpinner(spinner.Dot), spinner.WithStyle(hi))
	return model{labs: labs, tags: tags, topics: topics, prog: prog, run: run, search: ti, spin: sp}
}

func (m model) Init() tea.Cmd { return nil }

// visible applies search and filters to the lab list.
func (m model) visible() []Lab {
	var out []Lab
	for _, l := range m.labs {
		rec := m.prog.Get(l.Name)
		switch {
		case !l.Matches(m.search.Value()):
		case m.topicIdx > 0 && l.Topic != m.topics[m.topicIdx-1]:
		case m.tagIdx > 0 && !l.HasTag(m.tags[m.tagIdx-1]):
		case m.status == 1 && rec.Solved, m.status == 2 && !rec.Solved:
		case m.level > 0 && l.Level != levelNames[m.level]:
		default:
			out = append(out, l)
		}
	}
	return out
}

// countIn and solvedIn feed the sidebar's per-topic counts ("" = all topics).
func (m model) countIn(topic string) (n int) {
	for _, l := range m.labs {
		if topic == "" || l.Topic == topic {
			n++
		}
	}
	return n
}

func (m model) solvedIn(topic string) (n int) {
	for _, l := range m.labs {
		if (topic == "" || l.Topic == topic) && m.prog.Get(l.Name).Solved {
			n++
		}
	}
	return n
}

// scroll keeps the cursor inside the list, the table window around it, and the
// detail card's task text within its bounds.
func (m *model) scroll() {
	vis := m.visible()
	n, rows := len(vis), m.tableRows()
	m.cursor = max(min(m.cursor, n-1), 0)
	if m.cursor < m.offset {
		m.offset = m.cursor
	}
	if m.cursor >= m.offset+rows {
		m.offset = m.cursor - rows + 1
	}
	m.offset = max(min(m.offset, n-rows), 0)

	if n == 0 {
		m.taskOff, m.taskLab = 0, ""
		return
	}
	l := vis[m.cursor]
	if l.Name != m.taskLab { // another lab is selected: read it from the top
		m.taskOff, m.taskLab = 0, l.Name
	}
	total := len(taskLines(l, m.mainW()-4))
	m.taskOff = max(min(m.taskOff, total-m.taskRows(total)), 0)
}

func (m model) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width, m.height = msg.Width, msg.Height
		m.scroll()
		m.sol.SetWidth(m.width - 4)
		m.sol.SetHeight(m.height - 5)
		return m, nil

	case spinner.TickMsg:
		if m.scr != scrBooting && m.scr != scrChecking {
			return m, nil // stop spinning once the work is done
		}
		var cmd tea.Cmd
		m.spin, cmd = m.spin.Update(msg)
		return m, cmd

	case bootedMsg:
		if msg.err != nil {
			m.scr, m.flash = scrList, "could not start: "+msg.err.Error()
			m.scroll() // the error line takes a row from the card
			return m, nil
		}
		m.started, m.deadline = time.Now(), msg.deadline
		return m.openShell()

	case shellDoneMsg:
		if m.cancelShell != nil {
			m.cancelShell()
		}
		switch {
		case m.timeUp():
			return m.startCheck(false)
		case msg.code == exitGiveUp:
			return m.finish("gave-up", "")
		case msg.code == exitCheck:
			return m.startCheck(true)
		}
		m.scr = scrMenu
		return m, tick()

	case tickMsg:
		// Time can also run out while the learner sits in the menu.
		if m.scr != scrMenu {
			return m, nil
		}
		if m.timeUp() {
			return m.startCheck(false)
		}
		return m, tick()

	case checkedMsg:
		if m.scr != scrChecking {
			return m, nil // a stale result; the session has already moved on
		}
		switch {
		case msg.ok:
			m.took = time.Since(m.started)
			return m.finish("passed", msg.reason)
		case m.timeUp():
			return m.finish("timeout", msg.reason)
		case m.fromShell:
			// "check" typed in the lab: straight back in, with the reason.
			m.reason = msg.reason
			return m.openShell()
		default:
			m.scr, m.reason = scrMenu, msg.reason
			return m, tick()
		}

	case tea.KeyPressMsg:
		return m.onKey(msg)
	}
	return m, nil
}

func (m model) onKey(k tea.KeyPressMsg) (tea.Model, tea.Cmd) {
	key := k.String()
	switch m.scr {
	case scrList:
		if m.typing {
			if key == "enter" || key == "esc" {
				m.typing = false
				m.search.Blur()
				return m, nil
			}
			var cmd tea.Cmd
			m.search, cmd = m.search.Update(k)
			m.cursor = 0
			m.scroll()
			return m, cmd
		}
		vis := m.visible()
		switch key {
		case "q", "ctrl+c":
			return m, tea.Quit
		case "up", "k":
			m.cursor = max(m.cursor-1, 0)
		case "down", "j":
			m.cursor = min(m.cursor+1, max(len(vis)-1, 0))
		case "pgup":
			m.cursor -= m.tableRows()
		case "pgdown":
			m.cursor += m.tableRows()
		case "J", "shift+down":
			m.taskOff++ // scroll() below keeps it in bounds
		case "K", "shift+up":
			m.taskOff--
		case "home", "g":
			m.cursor = 0
		case "end", "G":
			m.cursor = len(vis) - 1
		case "tab":
			m.topicIdx = (m.topicIdx + 1) % (len(m.topics) + 1)
			m.cursor = 0
		case "shift+tab":
			m.topicIdx = (m.topicIdx + len(m.topics)) % (len(m.topics) + 1)
			m.cursor = 0
		case "/":
			m.typing = true
			return m, m.search.Focus()
		case "t":
			m.tagIdx = (m.tagIdx + 1) % (len(m.tags) + 1)
			m.cursor = 0
		case "s":
			m.status = (m.status + 1) % len(statusNames)
			m.cursor = 0
		case "l":
			m.level = (m.level + 1) % len(levelNames)
			m.cursor = 0
		case "c":
			m.search.SetValue("")
			m.tagIdx, m.status, m.level, m.topicIdx, m.cursor = 0, 0, 0, 0, 0
		case "enter":
			if len(vis) == 0 {
				return m, nil
			}
			m.cur, m.scr, m.flash, m.reason = vis[m.cursor], scrBooting, "", ""
			return m, tea.Batch(m.boot(), m.spin.Tick)
		}
		m.scroll()

	case scrMenu:
		switch key {
		case "c":
			return m.startCheck(false)
		case "r", "enter":
			return m.openShell()
		case "g", "ctrl+c":
			return m.finish("gave-up", "")
		}

	case scrResult:
		switch key {
		case "v":
			m.scr = scrSolution
			m.sol.SetContent(m.solutionText())
			m.sol.GotoTop()
		case "enter", "esc", "q":
			m.scr = scrList
			m.scroll() // a newly solved lab may have left the filtered list
		}

	case scrSolution:
		if key == "esc" || key == "q" || key == "enter" {
			m.scr = scrResult
			return m, nil
		}
		var cmd tea.Cmd
		m.sol, cmd = m.sol.Update(k)
		return m, cmd
	}
	return m, nil
}

func (m model) timeUp() bool { return !time.Now().Before(m.deadline.Add(-time.Second)) }

func (m model) boot() tea.Cmd {
	lab, run := m.cur, m.run
	return func() tea.Msg {
		d, err := run.Up(lab)
		return bootedMsg{deadline: d, err: err}
	}
}

// openShell hands the terminal to a shell inside the lab. Bubble Tea pauses
// itself while the shell runs and resumes when it exits.
func (m model) openShell() (tea.Model, tea.Cmd) {
	ctx, cancel := context.WithDeadline(context.Background(), m.deadline.Add(5*time.Second))
	m.cancelShell = cancel
	// Leave the menu state: a menu tick still queued from before the shell
	// must not start a second check when Bubble Tea resumes.
	m.scr = scrShell
	cmd := m.run.Shell(ctx, m.cur, m.deadline, m.reason)
	return m, tea.ExecProcess(cmd, func(err error) tea.Msg { return shellDoneMsg{code: exitCode(err)} })
}

// startCheck runs check.sh; fromShell means "check" was typed in the lab,
// so a failed check reopens the shell instead of showing the menu.
func (m model) startCheck(fromShell bool) (tea.Model, tea.Cmd) {
	m.scr, m.fromShell = scrChecking, fromShell
	return m, tea.Batch(m.check(), m.spin.Tick)
}

func (m model) check() tea.Cmd {
	lab, run := m.cur, m.run
	return func() tea.Msg {
		ok, reason := run.Check(lab)
		return checkedMsg{ok: ok, reason: reason}
	}
}

// finish records the attempt, removes the lab container and shows the result.
func (m model) finish(outcome, reason string) (tea.Model, tea.Cmd) {
	m.outcome, m.reason, m.scr = outcome, reason, scrResult
	if err := m.prog.Finish(m.cur.Name, outcome, m.took); err != nil {
		m.flash = "could not save progress: " + err.Error()
	}
	lab, run := m.cur, m.run
	return m, func() tea.Msg { run.Remove(lab); return nil }
}

func tick() tea.Cmd {
	return tea.Tick(time.Second, func(time.Time) tea.Msg { return tickMsg{} })
}

// ---- views (layout and styles live in view.go) ----

func (m model) View() tea.View {
	var s string
	switch m.scr {
	case scrList:
		s = m.listView()
	case scrBooting:
		s = m.busyView("starting the lab (boot + break)…")
	case scrShell:
		s = "" // never drawn: the shell has the terminal
	case scrMenu:
		s = m.menuView()
	case scrChecking:
		s = m.busyView("checking…")
	case scrResult:
		s = m.resultView()
	case scrSolution:
		s = m.solutionView()
	}
	v := tea.NewView(s)
	v.AltScreen = true
	return v
}

func (m model) solutionText() string {
	data, err := os.ReadFile(filepath.Join(m.cur.Dir, "solution.sh"))
	if err != nil {
		return err.Error()
	}
	return string(data)
}
