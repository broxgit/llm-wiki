package pyos

import (
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"unicode/utf8"
)

// ExpandUser is os.path.expanduser for the forms transcripts hold: ~ and ~/path.
func ExpandUser(p string) string {
	if p == "~" || strings.HasPrefix(p, "~/") {
		if home, err := os.UserHomeDir(); err == nil {
			return home + p[1:]
		}
	}
	return p
}

// Dirname is os.path.dirname, which unlike filepath.Dir gives "" for a bare name and
// cleans nothing but the slashes at the end.
func Dirname(p string) string {
	head := p[:strings.LastIndex(p, "/")+1]
	if head != "" && strings.Trim(head, "/") != "" {
		return strings.TrimRight(head, "/")
	}
	return head
}

// RealPath is os.path.realpath as Python does it when the path may not exist: each
// part that is a symlink is followed, a part that doesn't exist is kept as written,
// and ".." drops the last part of what has been resolved so far.
func RealPath(p string) string {
	if !filepath.IsAbs(p) {
		if cwd, err := os.Getwd(); err == nil {
			p = cwd + "/" + p
		}
	}
	out, _ := joinReal("", p, map[string]string{})
	return filepath.Clean(out)
}

func joinReal(path, rest string, seen map[string]string) (string, bool) {
	if strings.HasPrefix(rest, "/") {
		rest = rest[1:]
		path = "/"
	}
	for rest != "" {
		var name string
		name, rest, _ = strings.Cut(rest, "/")
		if name == "" || name == "." {
			continue
		}
		if name == ".." {
			if path != "" {
				dir, last := filepath.Split(path)
				path = strings.TrimRight(dir, "/")
				if dir != "" && path == "" {
					path = "/"
				}
				if last == ".." {
					path = join(join(path, ".."), "..")
				}
			} else {
				path = ".."
			}
			continue
		}
		next := join(path, name)
		st, err := os.Lstat(next)
		if err != nil || st.Mode()&os.ModeSymlink == 0 {
			path = next
			continue
		}
		if done, ok := seen[next]; ok {
			if done != "" {
				path = done
				continue
			}
			// A loop of links: give back what there is.
			return join(next, rest), false
		}
		seen[next] = ""
		target, err := os.Readlink(next)
		if err != nil {
			path = next
			continue
		}
		resolved, ok := joinReal(path, target, seen)
		if !ok {
			return join(resolved, rest), false
		}
		path = resolved
		seen[next] = path
	}
	return path, true
}

// join is os.path.join for two parts.
func join(a, b string) string {
	switch {
	case strings.HasPrefix(b, "/") || a == "":
		return b
	case strings.HasSuffix(a, "/"):
		return a + b
	}
	return a + "/" + b
}

// Glob turns a shell pattern into a regexp the way Python's fnmatch does:
// * matches anything, slashes included, ? one character, and [..] a set.
func Glob(glob string) *regexp.Regexp {
	var b strings.Builder
	b.WriteString(`(?s)\A(?:`)
	for i := 0; i < len(glob); i++ {
		c := glob[i]
		switch c {
		case '*':
			b.WriteString(".*")
		case '?':
			b.WriteString(".")
		case '[':
			j := i + 1
			if j < len(glob) && glob[j] == '!' {
				j++
			}
			if j < len(glob) && glob[j] == ']' {
				j++
			}
			for j < len(glob) && glob[j] != ']' {
				j++
			}
			if j >= len(glob) {
				b.WriteString(`\[`)
				continue
			}
			set := strings.ReplaceAll(glob[i+1:j], `\`, `\\`)
			if strings.HasPrefix(set, "!") {
				set = "^" + set[1:]
			} else if strings.HasPrefix(set, "^") {
				set = `\` + set
			}
			b.WriteString("[" + set + "]")
			i = j
		default:
			// The whole character, not one byte of it: string(c) of a byte would make
			// é (two bytes) two other letters.
			// A byte that isn't UTF-8 is the U+FFFD regexp reads it as in a name.
			r, size := utf8.DecodeRuneInString(glob[i:])
			if r == utf8.RuneError && size == 1 {
				b.WriteString(`\x{fffd}`)
			} else {
				b.WriteString(regexp.QuoteMeta(glob[i : i+size]))
			}
			i += size - 1
		}
	}
	b.WriteString(`)\z`)
	re, err := regexp.Compile(b.String())
	if err != nil {
		return regexp.MustCompile(`\A` + regexp.QuoteMeta(glob) + `\z`)
	}
	return re
}

// LessByParts orders two paths as Python orders Path objects: part by part.
func LessByParts(a, b string) bool {
	pa, pb := strings.Split(a, "/"), strings.Split(b, "/")
	for i := 0; i < len(pa) && i < len(pb); i++ {
		if pa[i] != pb[i] {
			return pa[i] < pb[i]
		}
	}
	return len(pa) < len(pb)
}
