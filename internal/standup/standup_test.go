package standup

import (
	"strings"
	"testing"
)

// The cases the standup fixture in tests/smoke.sh holds the Bash to, and a few more.
func TestNoteTitle(t *testing.T) {
	long := "Captured: 2026-01-01\n\n" + strings.Repeat("word ", 30) + "end\n"
	cases := []struct{ text, want string }{
		{"Captured: 2026-01-01\n\n# A heading\n", "A heading"},
		{"Captured: 2026-01-01\n\nThe decision was to keep it.\n\n# Later\n", "Later"},
		{"Captured: 2026-01-01\n\n  The decision was to keep it.  \r\n", "The decision was to keep it."},
		{"# \n\n# second\n", "second"},
		{"---\ntitle: x\n---\n\n-- 42 --\n", "-- 42 --"},
		{"Captured: 2026-01-01\n\n---\n", ""},
		{long, strings.TrimSuffix(strings.Repeat("word ", 24), " ") + "..."},
		{"Captured: 2026-01-01\n\n" + strings.Repeat("x", 130) + "\n", strings.Repeat("x", 130)},
	}
	for _, c := range cases {
		if got := noteTitle(c.text); got != c.want {
			t.Errorf("noteTitle(%q) = %q, want %q", c.text, got, c.want)
		}
	}
}

// Printed by Apple's bash 3.2 with LC_ALL=C: case "$name" in $pattern).
func TestCaseMatchLikeBash(t *testing.T) {
	cases := []struct {
		p, s string
		want bool
	}{
		{"*", "a/b/c", true},
		{"a*c", "a/b/c", true},
		{"*/c", "a/b/c", true},
		{"a/*", "a/b/c", true},
		{"?", "a", true},
		{"?", "ab", false},
		{"?", "/", true},
		{"a?c", "a/c", true},
		{"llm-*", "llm-wiki", true},
		{"llm-*", "my-llm-wiki", false},
		{"*wiki", "llm-wiki", true},
		{"*wiki*", "a-wiki-b", true},
		{"*", "", true},
		{"?", "", false},
		{"a", "a", true},
		{"a", "A", false},
		{"A*", "apple", false},
		{"*.md", ".md", true},
		{".*", ".hidden", true},
		{"*", ".hidden", true},
		{"**", "abc", true},
		{"a**c", "ac", true},
		{"*a*b*", "xxaybzb", true},
		{"*a*b", "xxaybzc", false},
		{"?*", "a", true},
		{"?*", "", false},
		{"*?", "", false},
		{"caf?", "caf\xc3\xa9", false},
		{"caf??", "caf\xc3\xa9", true},
		{"caf*", "caf\xc3\xa9", true},
	}
	for _, c := range cases {
		if got := caseMatch(c.p, c.s); got != c.want {
			t.Errorf("caseMatch(%q, %q) = %v, Bash gives %v", c.p, c.s, got, c.want)
		}
	}
}

// Brackets and backslashes are left to the Bash.
func TestFilterRefusesWhatItDoesNotMatch(t *testing.T) {
	for _, p := range []string{"[ab]*", `a\*`, "x[", "[[:alpha:]]"} {
		if _, err := newFilter(p, nil); err == nil {
			t.Errorf("--only %q was taken", p)
		}
		if _, err := newFilter("", []string{"ok", p}); err == nil {
			t.Errorf("--exclude %q was taken", p)
		}
	}
	if _, err := newFilter("a*", []string{"b?", "c"}); err != nil {
		t.Error(err)
	}
}

func TestExcluded(t *testing.T) {
	f, err := newFilter("a*", []string{"ab*", "*c"})
	if err != nil {
		t.Fatal(err)
	}
	for name, want := range map[string]bool{"ax": false, "b": true, "abx": true, "axc": true} {
		if got := f.excluded(name); got != want {
			t.Errorf("excluded(%q) = %v, want %v", name, got, want)
		}
	}
	none, _ := newFilter("", nil)
	if none.excluded("anything") {
		t.Error("no patterns should exclude nothing")
	}
}

// Printed by the expansions in cmd_standup: ${line#*[} then ${proj%%]*}.
func TestJournalProjectLikeBash(t *testing.T) {
	for line, want := range map[string]string{
		"- 10:00 [proj] did": "proj",
		"- no brackets":      "- no brackets",
		"- a]b[c]d":          "c",
		"- [x":               "x",
		"- x]":               "- x",
		"- [] y":             "",
	} {
		if got := journalProject(line); got != want {
			t.Errorf("journalProject(%q) = %q, Bash gives %q", line, got, want)
		}
	}
}
