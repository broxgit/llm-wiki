package tokens

import (
	"regexp"
	"strings"

	"github.com/broxgit/llm-wiki/internal/pyos"
)

// What a tool call that touches the wikis is: a lookup, or upkeep. The Python in
// wiki.sh's report_tokens and report_tokens_gemini has the same rule (wiki_cmd and
// wiki_kind), and tests/wiki-use-cases.tsv holds every copy to one answer for each
// command line in it: add a new spelling there.
type kind int

const (
	kindNone kind = iota // the call doesn't touch the wikis
	kindLookup
	kindUpkeep
)

var (
	lookupTools = []string{"wiki_read", "wiki_search", "wiki_start", "wiki_list"}
	upkeepTools = []string{"wiki_capture", "wiki_status", "wiki_feedback"}
	editTools   = map[string]bool{
		"Edit": true, "Write": true, "MultiEdit": true, "NotebookEdit": true,
		"write_file": true, "write_to_file": true, "replace_file_content": true, "multi_replace_file_content": true,
	}
	lookupSubs = map[string]bool{
		"find": true, "start": true, "which": true, "news": true, "tips": true,
		"patterns": true, "stats": true, "report": true, "standup": true, "help": true,
	}

	// What ends a program's name: a space or one of the shell's own characters.
	shellEnd = pyos.Space + `;&|<>()"'` + "`"
	// The plugin's command, the one its session hook names: .../plugins/data/<plugin>/bin/wiki.
	plugin = `/plugins/data/[^` + shellEnd + `]*/bin/wiki`

	// The word after wiki.sh or the plugin's command, which may be quoted, as a path
	// with $HOME in it often is, and after a wiki command that starts the line.
	subWord  = `[` + pyos.Space + `]+["']?([^` + shellEnd + `]+)`
	subAfter = regexp.MustCompile(`(?:wiki\.sh|` + plugin + `)["']?` + subWord)
	subFirst = regexp.MustCompile(`\A[` + pyos.Space + `]*wiki` + subWord)

	pluginCommand = regexp.MustCompile(plugin + `(?:[` + shellEnd + `]|\z)`)
	wikiCommand   = regexp.MustCompile(`\A[` + pyos.Space + `]*wiki[` + pyos.Space + `]`)
)

// isWikiCommand is the Python's wiki_cmd: whether a command line touches the wikis, by
// naming the collection, wiki.sh or the plugin's command, or by starting with wiki.
func isWikiCommand(cmd, wikis, wikisReal string) bool {
	return strings.Contains(cmd, wikis) || strings.Contains(cmd, wikisReal) ||
		strings.Contains(cmd, "~/wikis") || strings.Contains(cmd, "wiki.sh") ||
		pluginCommand.MatchString(cmd) || wikiCommand.MatchString(cmd)
}

func endsWithAny(name string, suffixes []string) bool {
	for _, s := range suffixes {
		if strings.HasSuffix(name, s) {
			return true
		}
	}
	return false
}

// classify files a call by its tool's name, then by a path it touched, then by the wiki
// subcommands in its command. byPath and byCmd say how the call touches the wikis.
func classify(name string, byPath, byCmd bool, cmd string) kind {
	switch {
	case endsWithAny(name, lookupTools):
		return kindLookup
	case endsWithAny(name, upkeepTools):
		return kindUpkeep
	case byPath:
		if editTools[name] {
			return kindUpkeep
		}
		return kindLookup
	case byCmd:
		subs := subAfter.FindAllStringSubmatch(cmd, -1)
		if m := subFirst.FindStringSubmatch(cmd); m != nil {
			subs = append(subs, m)
		}
		for _, m := range subs {
			if !lookupSubs[m[1]] {
				return kindUpkeep
			}
		}
		return kindLookup
	}
	return kindNone
}
