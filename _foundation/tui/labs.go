package main

import (
	"bufio"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

// Lab is one playable lab, read from labs/<topic>/<name>/README.md.
type Lab struct {
	Name  string
	Topic string
	Dir   string
	Title string        // from "# name: title"
	Level string        // Easy | Medium | Hard
	Time  time.Duration // time limit for a timed session
	Tags  []string
	Task  string // README body: what the learner is asked to do (no spoilers)
}

// Default limits when a README has no "**Time:**" field.
var defaultTime = map[string]time.Duration{"Easy": 15 * time.Minute, "Medium": 30 * time.Minute, "Hard": 45 * time.Minute}

// Discover finds every lab under root (the labs/ folder): <topic>/<name>/ holding
// break.sh. Topic folders starting with "_" (like _foundation) are skipped.
func Discover(root string) ([]Lab, error) {
	matches, err := filepath.Glob(filepath.Join(root, "*", "*", "break.sh"))
	if err != nil {
		return nil, err
	}
	var labs []Lab
	for _, m := range matches {
		dir := filepath.Dir(m)
		topic := filepath.Base(filepath.Dir(dir))
		if strings.HasPrefix(topic, "_") {
			continue
		}
		lab, err := readLab(dir)
		if err != nil {
			return nil, err
		}
		lab.Topic = topic
		labs = append(labs, lab)
	}
	sort.Slice(labs, func(i, j int) bool {
		if labs[i].Topic != labs[j].Topic {
			return labs[i].Topic < labs[j].Topic
		}
		return labs[i].Name < labs[j].Name
	})
	return labs, nil
}

func readLab(dir string) (Lab, error) {
	lab := Lab{Name: filepath.Base(dir), Dir: dir}
	f, err := os.Open(filepath.Join(dir, "README.md"))
	if err != nil {
		return lab, err
	}
	defer func() { _ = f.Close() }() // read-only: a close error changes nothing

	var task []string
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		line := sc.Text()
		switch {
		case strings.HasPrefix(line, "# "):
			// "# log-hog: a log that never stops growing" → title after the colon.
			_, title, _ := strings.Cut(strings.TrimPrefix(line, "# "), ": ")
			lab.Title = title
		case strings.HasPrefix(line, "**Level:**"):
			parseMeta(&lab, line)
		case strings.HasPrefix(line, "Check:"):
			// The TUI checks for you; the make command would only confuse.
		default:
			task = append(task, line)
		}
	}
	lab.Task = strings.TrimSpace(strings.Join(task, "\n"))
	if lab.Time == 0 {
		lab.Time = defaultTime[lab.Level]
	}
	if lab.Time == 0 {
		lab.Time = 15 * time.Minute
	}
	return lab, sc.Err()
}

// parseMeta reads "**Level:** Easy · **Time:** 10m · **Tags:** a, b".
func parseMeta(lab *Lab, line string) {
	for _, part := range strings.Split(strings.ReplaceAll(line, "**", ""), "·") {
		key, val, ok := strings.Cut(strings.TrimSpace(part), ":")
		if !ok {
			continue
		}
		val = strings.TrimSpace(val)
		switch key {
		case "Level":
			lab.Level = val
		case "Time":
			if d, err := time.ParseDuration(val); err == nil {
				lab.Time = d
			}
		case "Tags":
			for _, t := range strings.Split(val, ",") {
				if t = strings.TrimSpace(t); t != "" {
					lab.Tags = append(lab.Tags, t)
				}
			}
		}
	}
}

// HasTag reports an exact tag match ("linux" does not match "linux-bash").
func (l Lab) HasTag(tag string) bool {
	for _, t := range l.Tags {
		if t == tag {
			return true
		}
	}
	return false
}

// Matches is the free-text search: name, title, topic or any tag.
func (l Lab) Matches(q string) bool {
	q = strings.ToLower(strings.TrimSpace(q))
	if q == "" {
		return true
	}
	hay := strings.ToLower(strings.Join(append([]string{l.Name, l.Title, l.Topic}, l.Tags...), " "))
	return strings.Contains(hay, q)
}
