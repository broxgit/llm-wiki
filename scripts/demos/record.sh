#!/usr/bin/env bash
# record.sh: ask a real Claude Code agent the chat demos' questions, once, against the demo
# sandbox, and save each answer in scripts/demos/transcripts/ for the tapes to replay.
# A person runs this, in their own terminal: it needs a signed-in claude. build.sh and the
# tests never run it.
#
#   scripts/demos/record.sh              build a sandbox, check it, ask every question
#   scripts/demos/record.sh <name>...    only these questions, such as standup
#   scripts/demos/record.sh --dry-run    build and check the sandbox, and print each command,
#                                        without calling the agent
#
# The agent sees the sandbox and nothing of yours:
# - Its own Claude Code folder, CLAUDE_CONFIG_DIR, at $DEMO_CLAUDE_CONFIG or
#   ~/.local/state/llm-wiki/demo-claude-config, so your CLAUDE.md, memory, settings,
#   plugins and MCP servers aren't loaded. It signs in once, there: the first run says how.
# - This checkout as its only plugin (--plugin-dir), no MCP servers (--strict-mcp-config).
# - The demo sandbox's wikis: WIKIS_DIR and XDG_* point into it, and it starts in the
#   sandbox's code/harbor-api. The `wiki` command it is given runs with the sandbox as HOME.
# - Read, Grep, Glob, and Bash for the wiki command alone; anything else is refused
#   (--permission-mode dontAsk). No edits, no web.
# Before any question, `wiki start` and `wiki status` run as the agent's would, and the
# recording stops if either names anything outside the sandbox. Afterwards each answer is
# checked for your home folder, user name, git email, this checkout's path and the names of
# your own wikis, and isn't saved if one turns up. The sandbox's folder is written as ~ in a
# transcript, as the demos show it; nothing else is changed.
# Works with the bash that ships on macOS (3.2) and on Linux.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
OUT="$HERE/transcripts"
MODEL="${DEMO_MODEL:-sonnet}"
CFG="${DEMO_CLAUDE_CONFIG:-$HOME/.local/state/llm-wiki/demo-claude-config}"

# The questions: name, then what is asked.
QUESTIONS="standup	Give me today's stand-up update
open	What are my open tasks?
why	Why is the delivery queue in Postgres and not Redis?"

dry=no
names=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry=yes ;;
    -h | --help) sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) printf 'error: no option %s. Run: scripts/demos/record.sh --help\n' "$1" >&2; exit 2 ;;
    *) names[${#names[@]}]="$1" ;;
  esac
  shift
done
if [ ${#names[@]} -eq 0 ]; then
  while IFS="$(printf '\t')" read -r n _; do names[${#names[@]}]="$n"; done <<EOF
$QUESTIONS
EOF
fi
question() { printf '%s\n' "$QUESTIONS" | awk -F '\t' -v n="$1" '$1 == n { print $2; exit }'; }
for n in "${names[@]}"; do
  [ -n "$(question "$n")" ] || { printf 'error: no question called %s. They are: standup, open, why\n' "$n" >&2; exit 2; }
done
[ "$dry" = yes ] || command -v claude >/dev/null 2>&1 || { echo "error: claude isn't on your PATH" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "error: the demo sandbox needs python3" >&2; exit 2; }

# What must never be in an answer, read before anything else runs.
REAL_HOME="$HOME"
REAL_USER="${USER:-$(id -un 2>/dev/null || true)}"
REAL_EMAIL="$(git config --global user.email 2>/dev/null || true)"
# Your own wikis' names, other than the ones the sandbox has too.
REAL_WIKIS=""
for d in "${WIKIS_DIR:-$HOME/wikis}"/*/; do
  [ -d "$d" ] || continue
  d="${d%/}"; d="${d##*/}"
  case "$d" in billing | global | harbor-api | journal | inbox) ;; *) [ ${#d} -lt 4 ] || REAL_WIKIS="$REAL_WIKIS $d" ;; esac
done

T0="$(mktemp -d "${TMPDIR:-/tmp}/llm-wiki-record.XXXXXX")" || { echo "can't make a temp folder" >&2; exit 2; }
case "$T0" in /*) [ -d "$T0" ] || exit 2 ;; *) exit 2 ;; esac
trap 'rm -rf "$T0"' EXIT
S="$(cd "$T0" && pwd -P)/sandbox"
"$HERE/build.sh" --sandbox "$S" >/dev/null || { echo "error: the demo sandbox didn't build" >&2; exit 1; }
SH="$S/home"
# The wiki command the agent is given: the sandbox is its HOME, so what it prints says ~,
# and nothing it reads is yours.
printf '#!/bin/sh\nHOME=%s exec %s "$@"\n' "$SH" "$REPO/wiki.sh" > "$S/bin/wiki"
chmod +x "$S/bin/wiki"

# agent_env <command>...: run a command in the environment the agent gets.
agent_env() {
  env -u LLM_WIKI_GO -u LLM_WIKI_EXTENSIONS_DIR -u LLM_WIKI_HELPER_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDECODE -u CLAUDE_CODE_ENTRYPOINT \
    CLAUDE_CONFIG_DIR="$CFG" WIKIS_DIR="$SH/wikis" LLM_WIKI_DEFAULT_DIR="$SH/wikis" \
    XDG_CONFIG_HOME="$SH/.config" XDG_STATE_HOME="$SH/.state" XDG_DATA_HOME="$SH/.local/share" \
    LLM_WIKI_NO_GO=1 LLM_WIKI_CMD=wiki LLM_WIKI_NO_NOTIFY=1 TZ=UTC PATH="$S/bin:$PATH" "$@"
}

# leaks <file>: each thing of yours in a file, one a line, after the sandbox's folder is ~.
leaks() {
  local w
  [ -z "$REAL_HOME" ] || ! grep -qF -- "$REAL_HOME" "$1" || echo "your home folder, $REAL_HOME"
  ! grep -qF -- "$REPO" "$1" || echo "this checkout's path, $REPO"
  [ -z "$REAL_EMAIL" ] || ! grep -qiF -- "$REAL_EMAIL" "$1" || echo "your git email"
  [ -z "$REAL_USER" ] || ! grep -qw -- "$REAL_USER" "$1" || echo "your user name, $REAL_USER"
  ! grep -qE '(/Users/|/home/|/private/|/var/folders/)' "$1" || echo "a path outside the sandbox: $(grep -oE '(/Users/|/home/|/private/|/var/folders/)[^ )`"]*' "$1" | head -n 1)"
  for w in $REAL_WIKIS; do ! grep -qw -- "$w" "$1" || echo "the name of one of your wikis, $w"; done
}
# tidy <file>: the sandbox's folder as ~, as the demos show it.
tidy() { LC_ALL=C sed "s#$SH#~#g; s#$S#~#g" "$1"; }

# The check before any question: what the agent will read first names the sandbox alone.
echo "The sandbox is built. Checking what the agent will see first."
(cd "$SH/code/harbor-api" && agent_env wiki start && agent_env wiki status) > "$T0/first.raw" 2>&1
tidy "$T0/first.raw" > "$T0/first"
bad="$(leaks "$T0/first")"
wikis="$(agent_env wiki list --names 2>/dev/null | sort | tr '\n' ' ')"
if [ -n "$bad" ] || [ "$wikis" != "billing global harbor-api " ]; then
  echo "error: stopped before asking anything. What the agent would read first isn't the sandbox alone:" >&2
  [ -z "$bad" ] || printf '  %s\n' "$bad" >&2
  [ "$wikis" = "billing global harbor-api " ] || echo "  the wikis it would see: $wikis" >&2
  exit 1
fi
echo "ok: wiki start and wiki status name only billing, global and harbor-api, in the sandbox."

mkdir -p "$OUT"
status=0
for n in "${names[@]}"; do
  q="$(question "$n")"
  set -- claude -p "$q" --model "$MODEL" --plugin-dir "$REPO" --strict-mcp-config \
    --tools "Read,Grep,Glob,Bash" --allowedTools "Read" "Grep" "Glob" "Bash(wiki:*)" "Bash(wiki *)" \
    --permission-mode dontAsk --add-dir "$SH/wikis" --no-session-persistence
  shown="cd ~/code/harbor-api && claude -p \"$q\" --model $MODEL --plugin-dir <this checkout> --strict-mcp-config --tools \"Read,Grep,Glob,Bash\" --allowedTools Read Grep Glob \"Bash(wiki:*)\" \"Bash(wiki *)\" --permission-mode dontAsk --add-dir ~/wikis --no-session-persistence"
  if [ "$dry" = yes ]; then
    printf '\n%s: %s\n  %s\n  with CLAUDE_CONFIG_DIR=%s\n' "$n" "$q" "$shown" "$CFG"
    continue
  fi
  printf '\nAsking: %s\n' "$q"
  (cd "$SH/code/harbor-api" && agent_env "$@" </dev/null) > "$T0/$n.raw" 2>&1
  rc=$?
  if grep -qiE 'not logged in|please run /login|failed to authenticate|oauth' "$T0/$n.raw"; then
    echo "The demo's own Claude Code folder isn't signed in. Sign in there once, then run this again:" >&2
    printf '  CLAUDE_CONFIG_DIR=%s claude auth login\n' "$CFG" >&2
    exit 3
  fi
  if [ "$rc" != 0 ] || [ ! -s "$T0/$n.raw" ]; then
    printf 'error: claude stopped (exit %s) on %s:\n' "$rc" "$n" >&2
    sed 's/^/  /' "$T0/$n.raw" | head -n 10 >&2
    status=1
    continue
  fi
  tidy "$T0/$n.raw" > "$T0/$n.body"
  bad="$(leaks "$T0/$n.body")"
  if [ -n "$bad" ]; then
    printf 'error: not saved: the answer to %s holds something of yours:\n' "$n" >&2
    printf '  %s\n' "$bad" >&2
    status=1
    continue
  fi
  {
    printf '# Recorded %s by scripts/demos/record.sh, with %s, model %s.\n' "$(date -u +%Y-%m-%d)" "$(claude --version 2>/dev/null | head -n 1)" "$MODEL"
    printf '# Command, in the demo sandbox: %s\n' "$shown"
    printf '# The answer below is as the agent gave it. The sandbox'"'"'s folder is written as ~.\n'
    printf '# Question: %s\n' "$q"
    cat "$T0/$n.body"
  } > "$OUT/$n.txt"
  printf 'saved: scripts/demos/transcripts/%s.txt\n' "$n"
done
[ "$dry" = no ] || printf '\nDry run: nothing was asked. Without --dry-run, each answer goes in scripts/demos/transcripts/.\n'
exit "$status"
