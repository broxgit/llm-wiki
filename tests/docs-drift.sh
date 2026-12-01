#!/usr/bin/env bash
# docs-drift.sh: fail when the docs fall behind the code. A command ships and no guide names
# it, or a heading is renamed and a link to it lands at the top of the page.
#
#   tests/docs-drift.sh            check this checkout
#   tests/docs-drift.sh <root>     check another tree laid out the same way
#   tests/docs-drift.sh --anchors <file>   print the anchors a markdown file has
#
# Three checks, each failure one line saying which file to change:
# - every slash command in commands/ is named as /llm-wiki:<name> in docs/claude-code.md;
# - every command in wiki.sh's usage is named as `wiki <command>` in docs/using.md;
# - every relative link or image in README.md, docs/*.md (not docs/research/) and
#   tour/guide.md finds its file, and every #anchor a heading in it, made as GitHub makes
#   them.
# CI's lint job runs it on every pull request, a change to the guides alone included, which
# skips the smoke suite (scripts/ci-changes.sh). The suite's "Docs keep up with the code"
# section tests this script on a made-up tree, and opens no guide itself.
# It reads text only, in about a second. Works with the bash that ships on macOS (3.2) and on
# Linux.
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
W="$REPO/wiki.sh"
TAB="$(printf '\t')"

# drift_slash <root>: the slash commands in <root>/commands that docs/claude-code.md doesn't name.
drift_slash() {
  local f n
  for f in "$1"/commands/*.md; do
    [ -f "$f" ] || continue
    n="${f##*/}"; n="${n%.md}"
    grep -qF -- "/llm-wiki:$n" "$1/docs/claude-code.md" 2>/dev/null || printf '%s ' "/llm-wiki:$n"
  done
}
# drift_cmds <root>: the commands wiki.sh's usage lists that docs/using.md doesn't name as
# "wiki <command>". The usage is always this checkout's.
drift_cmds() {
  local c
  for c in $(LLM_WIKI_NO_GO=1 LLM_WIKI_STYLE=off "$W" --help | sed -n 's/^  \([a-z][a-z-]*\)\( .*\)\{0,1\}$/\1/p' | sort -u); do
    grep -qE -- "(^|[^a-z.-])wiki(\\.sh)? $c([^a-z-]|\$)" "$1/docs/using.md" 2>/dev/null || printf '%s ' "$c"
  done
}
# drift_link_list <file>...: "file<TAB>line<TAB>target" for each relative link or image,
# outside code blocks, inline code and HTML comments.
drift_link_list() {
  LC_ALL=C awk '
    function out(t) {
      if (t == "" || t ~ /^[A-Za-z][A-Za-z0-9+.-]*:/ || t ~ /^\//) return
      printf "%s\t%d\t%s\n", FILENAME, FNR, t
    }
    FNR == 1 { fence = "" }
    {
      s = $0
      if (fence != "") { if (s ~ "^[ \t]*" fence) fence = ""; next }
      if (s ~ /^[ \t]*(```|~~~)/) { fence = substr(s, match(s, /(```|~~~)/), 3); next }
      gsub(/`[^`]*`/, "", s)
      gsub(/<!--.*-->/, "", s)
      if (s ~ /^[ \t]*\[[^]]+\]:[ \t]+[^ \t]/) { t = s; sub(/^[ \t]*\[[^]]+\]:[ \t]+/, "", t); sub(/[ \t].*/, "", t); out(t) }
      while (match(s, /\]\([^)]*\)/)) {
        t = substr(s, RSTART + 2, RLENGTH - 3); s = substr(s, RSTART + RLENGTH)
        sub(/^[ \t]*</, "", t); sub(/>[ \t]*$/, "", t); sub(/[ \t]+".*$/, "", t)
        out(t)
      }
    }' "$@"
}
# drift_anchors <file>: the anchors a markdown file has: each heading as GitHub makes it (lower
# case, punctuation dropped, spaces as hyphens, -1 and on for a repeat), and any HTML id or name.
drift_anchors() {
  LC_ALL=C awk '
    BEGIN { fence = ""; keep = "abcdefghijklmnopqrstuvwxyz0123456789_- " }
    {
      s = $0
      if (fence != "") { if (s ~ "^[ \t]*" fence) fence = ""; next }
      if (s ~ /^[ \t]*(```|~~~)/) { fence = substr(s, match(s, /(```|~~~)/), 3); next }
      while (match(s, /(id|name)="[^"]+"/)) { a = substr(s, RSTART, RLENGTH); sub(/^[a-z]*="/, "", a); sub(/"$/, "", a); print a; s = substr(s, RSTART + RLENGTH) }
      s = $0
      if (s !~ /^#+[ \t]/) next
      sub(/^#+[ \t]+/, "", s); sub(/[ \t]+#+[ \t]*$/, "", s)
      while (match(s, /\]\([^)]*\)/)) s = substr(s, 1, RSTART) substr(s, RSTART + RLENGTH)
      s = tolower(s); t = ""
      for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (index(keep, c) || c > "~") t = t (c == " " ? "-" : c) }
      if (t in seen) { n = seen[t]; seen[t] = n + 1; print t "-" n } else { seen[t] = 1; print t }
    }' "$1"
}
# drift_links <root>: each link in README.md, docs/*.md and tour/guide.md under <root> whose
# file isn't there, or whose #anchor is no heading in it, one a line, with what to do.
drift_links() {
  local root="$1" f l t p a dest
  set --
  for f in "$root/README.md" "$root"/docs/*.md "$root/tour/guide.md"; do [ ! -f "$f" ] || set -- "$@" "$f"; done
  [ $# -gt 0 ] || return 0
  drift_link_list "$@" | while IFS="$TAB" read -r f l t; do
    p="${t%%#*}"; a=""
    case "$t" in *"#"*) a="${t#*#}" ;; esac
    if [ -z "$p" ]; then dest="$f"; else dest="$(dirname "$f")/$p"; fi
    if [ ! -e "$dest" ]; then
      printf '%s:%s links to %s, which is not there. Point it at a file that is.\n' "${f#"$root"/}" "$l" "$t"
    elif [ -n "$a" ] && [ -f "$dest" ] && ! drift_anchors "$dest" | grep -qxF -- "$a"; then
      printf '%s:%s links to #%s in %s, which has no such heading. Link to a heading it has.\n' "${f#"$root"/}" "$l" "$a" "${dest#"$(dirname "$f")"/}"
    fi
  done
}

if [ "${1:-}" = --anchors ]; then
  [ -f "${2:-}" ] || { echo "usage: tests/docs-drift.sh --anchors <file>" >&2; exit 2; }
  drift_anchors "$2"
  exit 0
fi
case "${1:-}" in -h | --help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
ROOT="${1:-$REPO}"
[ -d "$ROOT" ] || { echo "error: no folder $ROOT" >&2; exit 2; }
fails=0
m="$(drift_slash "$ROOT")"
if [ -n "$m" ]; then
  printf 'FAIL  docs/claude-code.md names every slash command. Not named there: %s. Each file in commands/ is a slash command: say in docs/claude-code.md what it does.\n' "${m% }"
  fails=$((fails + 1))
else
  echo "ok    docs/claude-code.md names every slash command"
fi
m="$(drift_cmds "$ROOT")"
if [ -n "$m" ]; then
  printf 'FAIL  docs/using.md names every command in wiki.sh'"'"'s usage. Not named there as "wiki <command>": %s. Add each to "All commands" in docs/using.md.\n' "${m% }"
  fails=$((fails + 1))
else
  echo "ok    docs/using.md names every command in wiki.sh's usage"
fi
m="$(drift_links "$ROOT")"
if [ -n "$m" ]; then
  echo "FAIL  every relative link in README.md, docs/*.md and tour/guide.md finds its file and heading:"
  printf '%s\n' "$m" | sed 's/^/        /'
  fails=$((fails + 1))
else
  echo "ok    every relative link in README.md, docs/*.md and tour/guide.md finds its file and heading"
fi
[ "$fails" = 0 ]
