package main

import (
	"encoding/json"
	"errors"
	"os"
	"time"
)

// Record is the learner's history for one lab.
type Record struct {
	Attempts int           `json:"attempts"`
	Solved   bool          `json:"solved"`
	Best     time.Duration `json:"best_ns,omitempty"` // fastest solve
	Last     string        `json:"last"`              // passed | failed | timeout | gave-up
	LastAt   time.Time     `json:"last_at"`
}

// Progress is stored as JSON next to the TUI (gitignored: it's personal).
type Progress struct {
	path string
	Labs map[string]*Record `json:"labs"`
}

func LoadProgress(path string) (*Progress, error) {
	p := &Progress{path: path, Labs: map[string]*Record{}}
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return p, nil // first run
	}
	if err != nil {
		return nil, err
	}
	if err := json.Unmarshal(data, p); err != nil {
		return nil, err
	}
	if p.Labs == nil {
		p.Labs = map[string]*Record{}
	}
	return p, nil
}

func (p *Progress) Get(name string) Record {
	if r, ok := p.Labs[name]; ok {
		return *r
	}
	return Record{}
}

// Finish records one finished attempt and saves the file.
func (p *Progress) Finish(name, result string, took time.Duration) error {
	r, ok := p.Labs[name]
	if !ok {
		r = &Record{}
		p.Labs[name] = r
	}
	r.Attempts++
	r.Last = result
	r.LastAt = time.Now()
	if result == "passed" {
		r.Solved = true
		if r.Best == 0 || took < r.Best {
			r.Best = took
		}
	}
	return p.save()
}

func (p *Progress) save() error {
	data, err := json.MarshalIndent(p, "", "  ")
	if err != nil {
		return err
	}
	// Write to a temp file then rename, so a crash never leaves half a file.
	tmp := p.path + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return err
	}
	return os.Rename(tmp, p.path)
}
