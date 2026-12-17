#!/bin/sh
# PreToolUse hook for the llm-wiki Claude Code plugin. reminders.py does the work; this
# wrapper makes the common case cheap.
# It hands the session the wiki reminders that apply to the tool call it is about to
# make: the lines under "## Reminders" in a wiki's wiki/conventions.md. A rule read at
# session start is often gone from mind two hours later, when it applies. The
# session-start hook writes each session's reminders, and reminders.py matches them.
# It also logs two things an agent doing them from memory mostly doesn't: a read of a
# wiki page (a lookup, in stats.csv) and the start of a handoff to a subagent
# (delegation-log.csv).
# A call that is neither of those, in a session with no reminders, never starts Python.
# A read, a search or a web call starts it only when it names a .md file under a wiki/
# folder, or when the session has a reminder for a tool by name. The tool's name, the path
# and the session are looked for in the call's text here; reminders.py checks them. A call
# whose tool or session can't be told here goes on to reminders.py.
# A hook must never block a session by accident: every path here exits 0.

# A background compile's own session gets its instructions in its prompt.
[ -z "${LLM_WIKI_BACKGROUND:-}" ] || exit 0
# With no home and no state folder named, there are no reminders to read.
[ -n "${XDG_STATE_HOME:-}" ] || [ -n "${HOME:-}" ] || exit 0
# That this hook ran, for wiki status: an empty file whose time is the last run, written by the
# shell itself, with no process started. Not through a link, and not into a pipe, which would
# block. Only in an absolute folder that is no link. See hooks/session-start.sh.
ran="${XDG_STATE_HOME:-${HOME:-}/.local/state}/llm-wiki/last-run"
case "$ran" in
  /*)
    if [ ! -L "$ran" ] && { [ -d "$ran" ] || mkdir -p "$ran" 2>/dev/null; }; then
      if [ ! -L "$ran/pre-tool-use" ] && { [ -f "$ran/pre-tool-use" ] || [ ! -e "$ran/pre-tool-use" ]; }; then true 2>/dev/null > "$ran/pre-tool-use"; fi
    fi
    ;;
esac
command -v python3 >/dev/null 2>&1 || exit 0
dir="${XDG_STATE_HOME:-${HOME:-}/.local/state}/llm-wiki/reminders"
input="$(cat 2>/dev/null)" || input=""
# The call's tool and session, a line each: the first "tool_name" and "session_id" keys, with
# any space around the colon. Either is empty when its key is there twice, as when the tool's
# input holds one of its own, so the input can't stand for the call.
fields="$(printf '%s\n' "$input" | LC_ALL=C awk '
  function look(s, k,    p, t) {
    while ((p = index(s, k)) > 0) {
      s = substr(s, p + length(k))
      t = s; sub(/^[ \t]*/, "", t)
      if (substr(t, 1, 1) != ":") continue
      t = substr(t, 2); sub(/^[ \t]*/, "", t)
      seen[k]++
      if (seen[k] == 1 && match(t, /^"[^"\\]*"/)) got[k] = substr(t, 2, RLENGTH - 2)
    }
  }
  { look($0, "\"tool_name\""); look($0, "\"session_id\"") }
  END {
    print (seen["\"tool_name\""] == 1 ? got["\"tool_name\""] : "")
    print (seen["\"session_id\""] == 1 ? got["\"session_id\""] : "")
  }' 2>/dev/null)" || fields=""
tool="$(printf '%s\n' "$fields" | sed -n 1p)"
sid="$(printf '%s\n' "$fields" | sed -n 2p)"
# by_name: the session has a reminder for a tool by name, a "tool" row in its file. A call
# whose session can't be read here goes on to reminders.py, which says what it couldn't read.
by_name() {
  [ -d "$dir" ] || return 1
  case "$sid" in '' | *[!A-Za-z0-9_-]*) return 0 ;; esac
  LC_ALL=C grep -q -- "^[a-z]*	tool	" "$dir/$sid.tsv" 2>/dev/null
}
case "$tool" in
  # A read matters when it names a markdown page under a wiki/ folder.
  Read)
    case "$input" in *'/wiki/'*'.md"'*) ;; *) by_name || exit 0 ;; esac ;;
  # A handoff is logged whether or not the session has reminders.
  Agent | Task | *start_session) ;;
  Bash | Edit | Write | MultiEdit | NotebookEdit) [ -d "$dir" ] || exit 0 ;;
  # A tool that can't be told here.
  '') ;;
  # Any other tool, such as Glob, Grep or an MCP server's: only a reminder by name applies.
  *) by_name || exit 0 ;;
esac
# reminders.py notes the errors it catches in hooks.log. One it can't catch, such as a
# file it can't even be read from, ends it with an exit code, noted here. -I: no module of
# the project's, on PYTHONPATH or in its folder, is loaded in place of Python's own.
{ hook_e="$(printf '%s' "$input" | python3 -I -S "$(dirname "$0")/reminders.py" "$dir" 2>&1 >&3 3>&-)"; hook_c=$?; } 3>&1
if [ "$hook_c" != 0 ]; then
  hook_note() { return 0; }
  # shellcheck source=hooks/hook-note.sh
  [ ! -r "$(dirname "$0")/hook-note.sh" ] || . "$(dirname "$0")/hook-note.sh" 2>/dev/null || true
  hook_note pre-tool-use "$hook_c" "reminders.py" "$hook_e"
fi
exit 0
