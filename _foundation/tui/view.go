package main

import (
	"fmt"
	"strings"
	"time"

	"charm.land/lipgloss/v2"
	"github.com/charmbracelet/x/ansi"
)

// One accent color everywhere (sidebar marker, selected row, focused borders,
// filled part of bars), so the whole app reads as one design.
const accent = "212"

var (
	cAccent = lipgloss.Color(accent)
	cMuted  = lipgloss.Color("245")
	cFaint  = lipgloss.Color("240")
	cSelBg  = lipgloss.Color("236") // background of the selected table row

	bold   = lipgloss.NewStyle().Bold(true)
	dim    = lipgloss.NewStyle().Foreground(cMuted)
	faint  = lipgloss.NewStyle().Foreground(cFaint)
	hi     = lipgloss.NewStyle().Bold(true).Foreground(cAccent)
	green  = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("114"))
	red    = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("204"))
	yellow = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("221"))

	levelStyle = map[string]lipgloss.Style{"Easy": green, "Medium": yellow, "Hard": red}

	sidebarBox = lipgloss.NewStyle().
			Width(sidebarW).
			Padding(0, 1).
			BorderStyle(lipgloss.RoundedBorder()).
			BorderForeground(cFaint)
	cardBox = lipgloss.NewStyle().
		Padding(0, 1).
		BorderStyle(lipgloss.RoundedBorder()).
		BorderForeground(cAccent)
	dialogBox = cardBox.Padding(1, 3)
)

const (
	sidebarW = 30 // outer width of the sidebar, border included
	minCardH = 10 // smallest outer height of the detail card
)

// ---- list screen: sidebar | table over detail card, footer below ----

func (m model) listView() string {
	body := lipgloss.JoinHorizontal(lipgloss.Top, m.sidebarView(), " ", m.mainView())
	keys := "↑↓ move · tab topic · / search · l level · s status · t tag · c clear · enter start · q quit"
	return lipgloss.JoinVertical(lipgloss.Left, body, faint.Render(fit(keys, m.width)))
}

func (m model) sidebarView() string {
	inner := sidebarW - 4 // border + padding
	solved := m.solvedIn("")
	lines := []string{
		hi.Render("◆ SadContainers"),
		bar(solved, len(m.labs), inner-9) + dim.Render(fmt.Sprintf(" %d/%d", solved, len(m.labs))),
		"",
		faint.Render("TOPICS"),
	}
	for i, t := range append([]string{""}, m.topics...) {
		name := t
		if t == "" {
			name = "all"
		}
		count := fmt.Sprintf("%d/%d", m.solvedIn(t), m.countIn(t))
		marker, style := "  ", dim
		if i == m.topicIdx {
			marker, style = "▌ ", hi
		}
		lines = append(lines, style.Render(spread(marker+name, count, inner)))
	}
	tag := "any"
	if m.tagIdx > 0 {
		tag = m.tags[m.tagIdx-1]
	}
	lines = append(lines, "", faint.Render("FILTERS"),
		filterLine("level", levelNames[m.level], inner),
		filterLine("status", statusNames[m.status], inner),
		filterLine("tag", tag, inner))
	return sidebarBox.Height(m.bodyH()).Render(strings.Join(lines, "\n"))
}

func filterLine(key, val string, w int) string {
	style := dim
	if val != "any" {
		style = hi
	}
	return dim.Render(key) + style.Render(fit(strings.Repeat(" ", max(8-len(key), 1))+val, w-len(key)))
}

func (m model) mainView() string {
	w := m.mainW()
	vis := m.visible()

	// Search line: always present, so the layout never jumps.
	search := faint.Render("/ search")
	if m.typing || m.search.Value() != "" {
		search = m.search.View()
	}
	n := m.tableRows()
	count := fmt.Sprintf("%d shown", len(vis))
	if len(vis) > n { // scroll position, like a pager
		count = fmt.Sprintf("%d–%d of %d", m.offset+1, min(m.offset+n, len(vis)), len(vis))
	}
	head := spread(search, dim.Render(count), w)

	// Table.
	nameW := w - 2 - 8 - 6 - 16
	header := faint.Render(fmt.Sprintf("  %-*s%-8s%-6s%s", nameW, "NAME", "LEVEL", "TIME", "STATUS"))
	rule := faint.Render(strings.Repeat("─", w))
	rows := []string{head, header, rule}
	for i := m.offset; i < min(m.offset+n, len(vis)); i++ {
		l := vis[i]
		name := pad(fit(l.Name, nameW-1), nameW)
		// The selected row gets a background across the whole table width;
		// every cell adds it to its own style so the colors stay.
		on := func(st lipgloss.Style) lipgloss.Style { return st }
		marker, nameStyle := "  ", lipgloss.NewStyle()
		if i == m.cursor {
			on = func(st lipgloss.Style) lipgloss.Style { return st.Background(cSelBg) }
			marker, nameStyle = "▌ ", hi
		}
		row := on(hi).Render(marker) + on(nameStyle).Render(name) +
			on(levelStyle[l.Level]).Render(pad(l.Level, 8)) +
			on(dim).Render(pad(shortDur(l.Time), 6)) + m.statusCell(l, on)
		rows = append(rows, row+on(lipgloss.NewStyle()).Render(strings.Repeat(" ", max(w-lipgloss.Width(row), 0))))
	}
	if len(vis) == 0 {
		rows = append(rows, dim.Render("  no labs match (c clears filters)"))
	}
	for len(rows) < n+3 {
		rows = append(rows, "")
	}
	table := strings.Join(rows, "\n")
	return lipgloss.JoinVertical(lipgloss.Left, table, m.cardView(vis, w))
}

// statusCell styles the status column; on adds the selected-row background.
func (m model) statusCell(l Lab, on func(lipgloss.Style) lipgloss.Style) string {
	rec := m.prog.Get(l.Name)
	switch {
	case rec.Solved:
		return on(green).Render("✔ " + rec.Best.Round(time.Second).String())
	case rec.Attempts > 0:
		return on(red).Render("✗ " + rec.Last)
	}
	return on(faint).Render("○ new")
}

func (m model) cardView(vis []Lab, w int) string {
	inner := w - 4
	var lines []string
	if len(vis) > 0 {
		l := vis[min(m.cursor, len(vis)-1)]
		meta := []string{levelStyle[l.Level].Render(l.Level), dim.Render(shortDur(l.Time) + " limit"), dim.Render(l.Topic)}
		if rec := m.prog.Get(l.Name); rec.Attempts > 0 {
			meta = append(meta, dim.Render(fmt.Sprintf("%d attempt(s)", rec.Attempts)))
		}
		lines = append(lines,
			bold.Render(fit(l.Title, inner)),
			strings.Join(meta, faint.Render(" · ")),
			faint.Render(fit("# "+strings.Join(l.Tags, " # "), inner)),
			"")
		task := taskLines(l, inner)
		total, rows := len(task), m.taskRows(len(task))
		end := min(m.taskOff+rows, total)
		lines = append(lines, task[m.taskOff:end]...)
		if total > rows {
			lines = append(lines, faint.Render(fit(fmt.Sprintf("J/K scroll · lines %d–%d of %d", m.taskOff+1, end, total), inner)))
		}
	}
	if m.flash != "" {
		lines = append([]string{red.Render(fit(m.flash, inner))}, lines...)
	}
	return cardBox.Width(w).Height(m.cardH()).Render(strings.Join(lines, "\n"))
}

// taskLines is the lab's task text wrapped to w cells.
func taskLines(l Lab, w int) []string {
	return strings.Split(lipgloss.NewStyle().Width(w).Render(reflow(l.Task)), "\n")
}

// taskRows is how many of total task lines the card shows at once. When they
// don't all fit, one row goes to the scroll hint.
func (m model) taskRows(total int) int {
	rows := m.cardH() - 2 - 4 // minus border; title, meta, tags, blank
	if m.flash != "" {
		rows--
	}
	if total > rows {
		rows--
	}
	return rows
}

// ---- in-game screens: one centered dialog each ----

func (m model) dialog(lines ...string) string {
	box := dialogBox.Width(min(max(m.width-8, 40), 72)).Render(strings.Join(lines, "\n"))
	return lipgloss.Place(m.width, m.height, lipgloss.Center, lipgloss.Center, box)
}

func (m model) labHeader() string {
	return hi.Render(m.cur.Name) + "\n" + dim.Render(m.cur.Title)
}

func (m model) busyView(what string) string {
	return m.dialog(m.labHeader(), "", m.spin.View()+" "+what)
}

func (m model) menuView() string {
	left := max(time.Until(m.deadline), 0)
	pct := 0
	if m.cur.Time > 0 {
		pct = int(100 * left / m.cur.Time)
	}
	clock := yellow
	if pct < 20 {
		clock = red
	}
	lines := []string{m.labHeader(), "",
		bar(pct, 100, 30) + " " + clock.Render(left.Round(time.Second).String()+" left")}
	if m.reason != "" {
		lines = append(lines, "", red.Render("Not solved yet"), dim.Render(m.reason))
	}
	lines = append(lines, "", keyHints("c", "check", "r", "back to shell", "g", "give up"))
	return m.dialog(lines...)
}

func (m model) resultView() string {
	var head string
	switch m.outcome {
	case "passed":
		head = green.Render("✔ SOLVED") + dim.Render(" in "+m.took.Round(time.Second).String())
		if best := m.prog.Get(m.cur.Name).Best; best > 0 {
			head += dim.Render(" · best " + best.Round(time.Second).String())
		}
	case "timeout":
		head = red.Render("⏰ TIME UP") + dim.Render(" · not solved")
	default:
		head = yellow.Render("Gave up")
	}
	lines := []string{m.labHeader(), "", head}
	switch {
	case m.outcome == "passed":
		// Most checks say nothing much on success; only an epilogue has several lines.
		if strings.Contains(m.reason, "\n") {
			lines = append(lines, "", m.reason)
		}
	case m.reason != "":
		lines = append(lines, "", dim.Render("check said: "+m.reason))
	}
	if m.flash != "" {
		lines = append(lines, "", red.Render(m.flash))
	}
	lines = append(lines, "", keyHints("v", "reference solution (spoiler)", "enter", "back to list"))
	return m.dialog(lines...)
}

func (m model) solutionView() string {
	title := spread(hi.Render("Reference solution · "+m.cur.Name),
		faint.Render(fmt.Sprintf("%3.0f%%", m.sol.ScrollPercent()*100)), m.sol.Width())
	box := cardBox.Render(title + "\n" + faint.Render(strings.Repeat("─", m.sol.Width())) + "\n" + m.sol.View())
	return lipgloss.JoinVertical(lipgloss.Left, box, faint.Render("↑↓/pgup/pgdn scroll · esc back"))
}

// ---- layout sizes ----

func (m model) bodyH() int     { return max(m.height-1, 20) } // all but the footer; lipgloss heights include borders
func (m model) mainW() int     { return max(m.width-sidebarW-1, 50) }
func (m model) cardH() int     { return max(m.bodyH()*2/5, minCardH) }  // taller terminals show more of the task
func (m model) tableRows() int { return max(m.bodyH()-3-m.cardH(), 3) } // minus search, header, rule

// ---- small helpers ----

// bar renders done/total as a gauge: ████────.
func bar(done, total, width int) string {
	filled := 0
	if total > 0 {
		filled = min(done*width/total, width)
	}
	return hi.Render(strings.Repeat("█", filled)) + faint.Render(strings.Repeat("─", width-filled))
}

// fit cuts s to w cells with an ellipsis.
func fit(s string, w int) string { return ansi.Truncate(s, max(w, 1), "…") }

// pad right-pads a plain string to w cells.
func pad(s string, w int) string { return s + strings.Repeat(" ", max(w-lipgloss.Width(s), 0)) }

// spread puts left and right at the two ends of a w-cell line.
func spread(left, right string, w int) string {
	gap := w - lipgloss.Width(left) - lipgloss.Width(right)
	return left + strings.Repeat(" ", max(gap, 1)) + right
}

func keyHints(pairs ...string) string {
	var parts []string
	for i := 0; i+1 < len(pairs); i += 2 {
		parts = append(parts, hi.Render(pairs[i])+" "+dim.Render(pairs[i+1]))
	}
	return strings.Join(parts, faint.Render("  ·  "))
}

// reflow joins a README's hard-wrapped paragraph lines so the card can wrap
// them to its own width. Lists and indented code keep their line breaks.
func reflow(text string) string {
	paras := strings.Split(text, "\n\n")
	for i, p := range paras {
		keep := false
		for _, line := range strings.Split(p, "\n") {
			t := strings.TrimSpace(line)
			if strings.HasPrefix(line, "  ") || strings.HasPrefix(t, "- ") || strings.HasPrefix(t, "* ") || strings.HasPrefix(t, "|") {
				keep = true
			}
		}
		if !keep {
			paras[i] = strings.Join(strings.Fields(p), " ")
		}
	}
	return strings.Join(paras, "\n\n")
}

// shortDur prints 10m0s as "10m".
func shortDur(d time.Duration) string {
	if d%time.Minute == 0 {
		return fmt.Sprintf("%dm", int(d.Minutes()))
	}
	return d.String()
}
