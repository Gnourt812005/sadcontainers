#!/usr/bin/env bash
# SPOILER: builds the wordstats history. Runs as root inside the lab via stdin.
# The history has one commit that does not compile (a typo, fixed one commit later)
# and one real regression that stays in place until HEAD. Positions are random per boot;
# check.sh recomputes the answer from the repo, so nothing here is stored.
set -euo pipefail

repo=/home/learner/wordstats
rm -rf "$repo" /home/learner/answer.txt
mkdir -p "$repo"
cd "$repo"
git init -q -b main

# Fixed identity and dates: the same positions always give the same hashes.
export GIT_AUTHOR_NAME=Dev GIT_AUTHOR_EMAIL=dev@example.test
export GIT_COMMITTER_NAME=Dev GIT_COMMITTER_EMAIL=dev@example.test
base=$(date -u -d '2026-11-02T09:00:00Z' +%s)

# Commit with message $2, dated $1 hours after the base time.
commit() {
  local when
  when=$(date -u -d "@$((base + $1 * 3600))" '+%Y-%m-%dT%H:%M:%S')
  GIT_AUTHOR_DATE="$when +0000" GIT_COMMITTER_DATE="$when +0000" git commit -q -m "$2"
}

cat > go.mod <<'EOF'
module wordstats

go 1.22
EOF

cat > wordstats.go <<'EOF'
// Package wordstats counts and ranks the words in a block of text.
package wordstats

import (
	"sort"
	"strings"
	"unicode"
)

// Words splits text into words: runs of letters and digits.
func Words(text string) []string {
	return strings.FieldsFunc(text, func(r rune) bool {
		return !unicode.IsLetter(r) && !unicode.IsDigit(r)
	})
}

// Count returns how many times each word appears. Words are matched
// case-insensitively, so "The" and "the" count as one word.
func Count(text string) map[string]int {
	counts := make(map[string]int)
	for _, w := range Words(text) {
		counts[strings.ToLower(w)]++
	}
	return counts
}

// Top returns the n most frequent words, most frequent first. Ties are
// sorted alphabetically so the output is stable.
func Top(text string, n int) []string {
	counts := Count(text)
	words := make([]string, 0, len(counts))
	for w := range counts {
		words = append(words, w)
	}
	sort.Slice(words, func(i, j int) bool {
		if counts[words[i]] != counts[words[j]] {
			return counts[words[i]] > counts[words[j]]
		}
		return words[i] < words[j]
	})
	if n < len(words) {
		words = words[:n]
	}
	return words
}
EOF

cat > wordstats_test.go <<'EOF'
package wordstats

import (
	"reflect"
	"testing"
)

func TestWords(t *testing.T) {
	got := Words("  hello, world! 42 ")
	want := []string{"hello", "world", "42"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Words = %q, want %q", got, want)
	}
}

func TestCountBasic(t *testing.T) {
	got := Count("the cat and the hat")
	if got["the"] != 2 || got["cat"] != 1 {
		t.Fatalf("Count = %v", got)
	}
}

func TestCountIgnoresCase(t *testing.T) {
	got := Count("The the THE")
	if got["the"] != 3 {
		t.Fatalf(`Count["the"] = %d, want 3`, got["the"])
	}
}

func TestTop(t *testing.T) {
	got := Top("b a b c a b", 2)
	want := []string{"b", "a"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Top = %q, want %q", got, want)
	}
}
EOF

cat > README.md <<'EOF'
# wordstats

Counts and ranks the words in a block of text.

Run the tests with `go test ./...`.
EOF

cat > CHANGELOG.md <<'EOF'
# Changelog

EOF

git add -A
commit 0 "Start wordstats: count and rank words"

# Filler commits only add a changelog line; the three special ones touch wordstats.go.
msgs=(
  "Document Words separator rules" "Add changelog entry for Words" "Tidy imports"
  "Add TestTop case for ties" "Note Count return type in docs" "Rename local variable in Top"
  "Explain tie-break order in Top" "Add changelog entry for Count" "Add changelog entry for Top"
  "Test Words with punctuation only" "Trim trailing spaces in README" "Add usage example to README"
  "Simplify Words closure" "Add changelog entry for tests" "Reword package comment"
  "Document zero n in Top" "Test Count on empty input" "Add changelog for empty input"
  "Comment sort comparator" "Remove stray blank line" "Reflow Count doc comment"
  "Add changelog entry for docs" "Test Top with n larger than vocabulary" "Add changelog entry for edge cases"
  "Document package layout" "Fix typo in README" "Use reflect.DeepEqual in tests"
  "Add changelog entry for test helpers" "Mention unicode in Words docs" "Add changelog entry for unicode"
  "Group test cases by function" "Add changelog entry for grouping" "Explain why ties sort alphabetically"
  "Add changelog entry for comments" "Update README status section" "Add changelog entry for README"
  "Polish changelog wording" "Prepare release notes draft" "Add changelog entry for release notes"
)

# Where the compile break goes (8..14), the fix one commit later, and the regression after it.
n=$((8 + RANDOM % 7))
b=$((n + 4 + RANDOM % 18))

for i in $(seq 1 39); do
  msg=${msgs[$((i - 1))]}
  if [[ $i -eq $n ]]; then
    # Compile break: a typo in a package function name. The package does not build.
    sed -i 's/strings\.ToLower(/strings.ToLowre(/' wordstats.go
    msg="Count: tidy the lowercasing call"
  elif [[ $i -eq $((n + 1)) ]]; then
    sed -i 's/strings\.ToLowre(/strings.ToLower(/' wordstats.go
    msg="Count: fix typo in the lowercasing call"
  elif [[ $i -eq $b ]]; then
    # Real regression: lowercasing dropped, so "The" and "the" are counted apart.
    sed -i 's/counts\[strings\.ToLower(w)\]/counts[w]/' wordstats.go
    msg="perf: skip lowercasing in Count, callers already lowercase"
  else
    echo "- $msg" >> CHANGELOG.md
  fi
  git add -A
  commit "$i" "$msg"
done

chown -R learner:learner "$repo"
