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
# The agent sees the sandbox and nothing of yours. claude runs with the sandbox as its HOME,
# in a cleared environment (env -i, with PATH, TERM, LANG, TMPDIR, USER and SHELL passed
# on), so its session hooks and every command it runs have that HOME too, and nothing it
# reads under ~ is yours: not your wikis, your ~/.claude, your plugin install or your setup.
# - The sandbox is built fresh in a temp folder for each run, and removed after: the tour's
#   wikis and code, the demos' made-up week, every note compiled. Not under your home
#   folder: Claude Code reads a CLAUDE.md in every folder above the one it starts in, and
#   your home folder holds yours. The run stops if any folder above the agent's working
#   folder holds a CLAUDE.md, CLAUDE.local.md, AGENTS.md or .claude, and claude runs with
#   CLAUDE_CODE_DISABLE_CLAUDE_MDS=1 besides.
# - Claude Code's folder, CLAUDE_CONFIG_DIR, is the sandbox's own, so your CLAUDE.md, memory,
#   settings, plugins and MCP servers aren't loaded.
# - It signs in with a token you make once with `claude setup-token`, in your own terminal,
#   and export as CLAUDE_CODE_OAUTH_TOKEN. Only the claude process gets it: never the checks,
#   never a file, never this script's output. claude runs with
#   CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1, which strips credentials from the environments of its
#   hooks and Bash commands. An answer or output that holds the token is not saved.
# - This checkout as its only plugin (--plugin-dir), no MCP servers (--strict-mcp-config).
# - `wiki` on the PATH is the plugin's own command, as on a machine set up with the plugin,
#   so the session hook tells the agent to run `wiki` and has nothing to offer to set up.
# - Read, Grep and Glob in its working folders alone, the sandbox's code/harbor-api and
#   wikis, and Bash for the wiki command alone; anything else is refused. No edits, no web.
#   The sandbox holds no file that names this checkout or your home folder: the tour's own
#   command and marker, which do, are taken out of it.
# Before any question, `wiki start`, `wiki status` and the session hook run in the agent's
# environment and in a bare one (the sandbox's own variables and a minimal PATH), and the
# recording stops on any difference, or if they name anything outside the sandbox.
# An answer isn't saved when the agent was refused a tool call (each refused command is
# printed), when it says it couldn't run something, or offers to set wiki up, or when it
# holds your home folder, user name, git email, this checkout's path or one of your own
# wikis' names. The sandbox's folder is written as ~ in a transcript, as the demos show it;
# nothing else is changed.
# Works with the bash that ships on macOS (3.2) and on Linux.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
OUT="$HERE/transcripts"
MODEL="${DEMO_MODEL:-sonnet}"
# The plugin's data folder is named from its id. Loaded with --plugin-dir, this checkout's
# is llm-wiki-inline, as a real run showed.
PLUGIN_ID="${DEMO_PLUGIN_ID:-llm-wiki-inline}"

# The questions: name, then what is asked.
QUESTIONS="standup	Give me today's stand-up update
open	What are my open tasks?
why	Why is the delivery queue in Postgres and not Redis?"

dry=no
names=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry=yes ;;
    -h | --help) sed -n '2,44p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

# The sign-in token: taken out of this script's environment at once, so nothing it starts
# but claude can see it. Kept in TOKEN, which nothing prints.
TOKEN="${CLAUDE_CODE_OAUTH_TOKEN:-}"
unset CLAUDE_CODE_OAUTH_TOKEN
if [ "$dry" = no ] && [ -z "$TOKEN" ]; then
  cat >&2 <<'EOF'
error: record.sh signs the agent in with a token in CLAUDE_CODE_OAUTH_TOKEN, and it isn't set.
In your own terminal, not in an agent's:
  1. claude setup-token
     It opens your browser to approve, then prints a token that lasts a year. It saves it nowhere.
  2. export CLAUDE_CODE_OAUTH_TOKEN=<the token it printed>
  3. scripts/demos/record.sh
The token stays in that terminal only. Close it when you're done. Claude Code's docs don't say
how to revoke one; claude.ai's settings are the place to look for it.
EOF
  exit 2
fi
# has_token <file>: whether a file holds the token. It reaches awk through its environment,
# never a command line.
has_token() { [ -n "$TOKEN" ] && TOK="$TOKEN" LC_ALL=C awk 'index($0, ENVIRON["TOK"]) { f = 1 } END { exit !f }' "$1"; }
# redact: standard input with the token as <token>, for anything printed or saved.
redact() {
  if [ -z "$TOKEN" ]; then cat; return; fi
  TOK="$TOKEN" LC_ALL=C awk '{ t = ENVIRON["TOK"]; while ((i = index($0, t)) > 0) $0 = substr($0, 1, i - 1) "<token>" substr($0, i + length(t)); print }'
}

# What must never be in an answer, read before anything else runs.
REAL_HOME="$HOME"
REAL_USER="${USER:-$(id -un 2>/dev/null || true)}"
REAL_EMAIL="$(git config --global user.email 2>/dev/null || true)"
# This checkout and, when it is a worktree, the main one, in full and as ~ paths.
MAIN="$(cd "$REPO" && cd "$(git rev-parse --git-common-dir 2>/dev/null)/.." 2>/dev/null && pwd -P || true)"
CHECKOUTS=""
for c in "$REPO" "$MAIN"; do
  [ -n "$c" ] || continue
  CHECKOUTS="$CHECKOUTS
$c"
  case "$c" in "$HOME"/*) CHECKOUTS="$CHECKOUTS
~${c#"$HOME"}" ;; esac
done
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
# The sandbox, in this run's temp folder, removed with it.
S="$(cd "$T0" && pwd -P)/sandbox"
"$HERE/build.sh" --sandbox "$S" >/dev/null || { echo "error: the demo sandbox didn't build" >&2; exit 1; }
CFG="$S/claude-config"
mkdir -p "$CFG"
SH="$S/home"
# The wiki command for the checks below: the sandbox is its HOME, so what it prints says ~,
# and nothing it reads is yours.
printf '#!/bin/sh\nHOME=%s exec %s "$@"\n' "$SH" "$REPO/wiki.sh" > "$S/bin/wiki"
chmod +x "$S/bin/wiki"

# Settled, as a wiki is between sessions: the notes the tour and the fixtures left waiting
# are logged as compiled, so no answer ends on them.
for w in harbor-api billing global; do
  (cd "$SH/code/harbor-api" && "$S/bin/wiki" pending "$w" 2>/dev/null) | sed -n 's/^\(raw\/[^ ]*\.md\).*/\1/p' | while IFS= read -r f; do
    t="${f##*/}"; t="${t%.md}"; t="${t#????-??-??-??????-}"
    HOME="$SH" WIKIS_DIR="$SH/wikis" XDG_CONFIG_HOME="$SH/.config" XDG_STATE_HOME="$SH/.state" LLM_WIKI_NO_GO=1 \
      "$REPO/wiki.sh" log "$w" ingest "$t" --source "$f" >/dev/null
  done
done
(HOME="$SH" WIKIS_DIR="$SH/wikis" XDG_CONFIG_HOME="$SH/.config" XDG_STATE_HOME="$SH/.state" LLM_WIKI_NO_GO=1 \
  "$REPO/wiki.sh" sync harbor-api -m "harbor-api: compile" >/dev/null 2>&1) || true

# What only the tour needs, and names this checkout: its own command, ~/wiki, which runs
# this checkout's wiki.sh by its full path, and its marker. An agent that finds them goes
# for that path. The demos' made-up session transcripts go too, as no question here reads
# them and they hold the sandbox's full path. The tips are muted: a session hook hands one
# to the agent, and it would talk about the tip.
rm -f "$SH/wiki" "$SH/.llm-wiki-tour"
# The journal's settings were written with the tour's command and the code's full path:
# as plain `wiki` and ~/code they mean the same here.
j="$SH/wikis/journal/config"
LC_ALL=C sed "s#$SH/wiki #wiki #g; s#=$SH/#=~/#" "$j" > "$j.tmp" && mv "$j.tmp" "$j"
git -C "$SH/wikis" commit -qam "The demo's settings, without the sandbox's full path" >/dev/null 2>&1 || true
rm -rf "$SH/.claude"
tips="$(HOME="$SH" WIKIS_DIR="$SH/wikis" XDG_CONFIG_HOME="$SH/.config" XDG_STATE_HOME="$SH/.state" LLM_WIKI_NO_GO=1 \
  "$REPO/wiki.sh" tips --mute '?' 2>&1 | sed -n 's/.*Tips: //p')"
for t in $tips; do
  HOME="$SH" WIKIS_DIR="$SH/wikis" XDG_CONFIG_HOME="$SH/.config" XDG_STATE_HOME="$SH/.state" LLM_WIKI_NO_GO=1 \
    "$REPO/wiki.sh" tips --mute "$t" >/dev/null 2>&1
done
[ -n "$tips" ] || { echo "error: couldn't list the tips to mute them" >&2; exit 1; }

# The agent's `wiki`: the plugin's own command. Its session hook writes it under the plugin's
# data folder, and tells the agent to run plain `wiki` only when `wiki` on the PATH is that
# file. Otherwise it gives the full path, which the allow rule doesn't match, and offers to
# run `wiki link`. The hook writes it here once first, where claude will look, and `wiki`
# on the PATH becomes a link to it. The hook leaves a command it finds unchanged alone.
pdata="$CFG/plugins/data/$PLUGIN_ID"
SHIM="$pdata/bin/wiki"
# sandbox_vars: the variables both environments below set, one a line.
sandbox_vars() {
  printf '%s\n' "HOME=$SH" "WIKIS_DIR=$SH/wikis" "LLM_WIKI_DEFAULT_DIR=$SH/wikis" \
    "XDG_CONFIG_HOME=$SH/.config" "XDG_STATE_HOME=$SH/.state" "XDG_DATA_HOME=$SH/.local/share" \
    "LLM_WIKI_NO_GO=1" "LLM_WIKI_CMD=wiki" "LLM_WIKI_NO_NOTIFY=1" "TZ=UTC" "DISABLE_AUTOUPDATER=1"
}
# agent_env <command>...: run a command in the environment the agent gets: cleared, with the
# sandbox as HOME, and only what claude needs from yours passed on.
agent_env() {
  local IFS='
'
  # shellcheck disable=SC2046
  env -i $(sandbox_vars) PATH="$S/bin:$PATH" TERM="${TERM:-dumb}" LANG="${LANG:-en_US.UTF-8}" \
    TMPDIR="${TMPDIR:-/tmp}" USER="${USER:-}" LOGNAME="${LOGNAME:-${USER:-}}" SHELL="${SHELL:-/bin/sh}" \
    CLAUDE_CONFIG_DIR="$CFG" "$@"
}
# bare_env <command>...: the sandbox's own variables and the plainest PATH that runs wiki.sh.
# shellcheck disable=SC2329
bare_env() {
  local IFS='
' p c
  p="$S/bin:/usr/bin:/bin"
  for c in python3 git; do p="$p:$(dirname "$(command -v "$c")")"; done
  # shellcheck disable=SC2046
  env -i $(sandbox_vars) PATH="$p" "$@"
}

# leaks <file>: each thing of yours in a file, one a line, after the sandbox's folder is ~.
leaks() {
  local w
  [ -z "$REAL_HOME" ] || ! grep -qF -- "$REAL_HOME" "$1" || echo "your home folder, $REAL_HOME"
  local c
  while IFS= read -r c; do
    [ -z "$c" ] || ! grep -qF -- "$c" "$1" || echo "this checkout's path, $c"
  done <<EOF
$CHECKOUTS
EOF
  [ -z "$REAL_EMAIL" ] || ! grep -qiF -- "$REAL_EMAIL" "$1" || echo "your git email"
  [ -z "$REAL_USER" ] || ! grep -qw -- "$REAL_USER" "$1" || echo "your user name, $REAL_USER"
  ! grep -qE '(/Users/|/home/|/private/|/var/folders/)' "$1" || echo "a path outside the sandbox: $(grep -oE '(/Users/|/home/|/private/|/var/folders/)[^ )`"]*' "$1" | head -n 1)"
  for w in $REAL_WIKIS; do ! grep -qw -- "$w" "$1" || echo "the name of one of your wikis, $w"; done
}
# tidy <file>: the sandbox's folder as ~, as the demos show it.
tidy() { LC_ALL=C sed "s#$SH#~#g; s#$S#~#g" "$1" | redact; }

# The check before any question: what the agent will read first names the sandbox alone.
echo "The sandbox is built. Checking what the agent will see first."
printf '{"session_id":"record-shim","cwd":"%s","hook_event_name":"SessionStart","source":"startup"}' "$SH/code/harbor-api" \
  | (cd "$SH/code/harbor-api" && agent_env CLAUDE_PLUGIN_ROOT="$REPO" CLAUDE_PLUGIN_DATA="$pdata" bash "$REPO/hooks/session-start.sh") >/dev/null 2>&1
[ -x "$SHIM" ] || { echo "error: the plugin's session hook didn't write its wiki command at $SHIM" >&2; exit 1; }
ln -sf "$SHIM" "$S/bin/wiki"

# Above the agent's working folder, no folder may hold instructions of its own: Claude Code
# reads them on the way up to /. Only whether each is there is looked at, never what it says.
d="$SH/code/harbor-api"
while :; do
  for f in CLAUDE.md CLAUDE.local.md AGENTS.md .claude; do
    if [ -e "$d/$f" ] || [ -L "$d/$f" ]; then
      echo "error: stopped before asking anything. $d/$f is above the agent's working folder, and Claude Code would read it." >&2
      echo "  The sandbox is built under ${TMPDIR:-/tmp}: set TMPDIR to a folder with no such file above it." >&2
      exit 1
    fi
  done
  [ "$d" = / ] && break
  d="$(dirname "$d")"
done
echo "ok: no folder above the agent's working folder holds instructions of its own."

# Three things: wiki start and wiki status, run by the agent's own wiki command, and what
# the plugin's session hook hands the agent, run as claude runs it. They run twice: in the
# agent's environment, and in a bare one with only the sandbox's own variables. Any
# difference, once the plugin's data folder is written alike, is something the agent's
# environment brought in, whatever it is called, and stops the recording. The name check
# below can't tell a wiki called llm-wiki from the product's own name, which the hook
# prints, so a name that the bare run prints too is left out of it: the comparison, the
# `wiki list` check and the path checks still cover that wiki.
# precheck <env function>: the three, in that environment, tidied.
precheck() {
  {
    (cd "$SH/code/harbor-api" && "$1" "$S/bin/wiki" start && "$1" "$S/bin/wiki" status)
    printf '{"session_id":"record-check","cwd":"%s","hook_event_name":"SessionStart","source":"startup"}' "$SH/code/harbor-api" \
      | (cd "$SH/code/harbor-api" && "$1" CLAUDE_PLUGIN_ROOT="$REPO" CLAUDE_PLUGIN_DATA="$pdata" bash "$REPO/hooks/session-start.sh") \
      | python3 -c 'import json, sys; print(json.load(sys.stdin)["hookSpecificOutput"]["additionalContext"])'
  } 2>&1 | tidy /dev/stdin | LC_ALL=C sed "s#$pdata#<plugin data>#g; s#~${pdata#"$REAL_HOME"}#<plugin data>#g"
}
precheck agent_env > "$T0/first"
precheck bare_env > "$T0/baseline"
kept=""
for w in $REAL_WIKIS; do grep -qw -- "$w" "$T0/baseline" || kept="$kept $w"; done
REAL_WIKIS="$kept"
bad="$(leaks "$T0/first")"
diffs="$(diff "$T0/baseline" "$T0/first" | grep '^[<>]' | head -n 6)"
wikis="$(agent_env "$S/bin/wiki" list --names 2>/dev/null | sort | tr '\n' ' ')"
if [ -n "$bad" ] || [ -n "$diffs" ] || [ "$wikis" != "billing global harbor-api " ]; then
  echo "error: stopped before asking anything. What the agent would read first isn't the sandbox alone:" >&2
  [ -z "$bad" ] || printf '  %s\n' "$bad" >&2
  [ -z "$diffs" ] || { echo "  the agent's environment reads differently from a bare one (> is the agent's):"; printf '%s\n' "$diffs" | sed 's/^/    /'; } >&2
  [ "$wikis" = "billing global harbor-api " ] || echo "  the wikis it would see: $wikis" >&2
  exit 1
fi
echo "ok: wiki start, wiki status and the session hook name only billing, global and harbor-api, and read the same in the agent's environment as in a bare one."
pend="$(cd "$SH/code/harbor-api" && agent_env "$S/bin/wiki" pending 2>/dev/null | grep -v 'nothing waiting' || true)"
if [ -n "$pend" ]; then echo "error: notes still wait to be compiled: $pend" >&2; exit 1; fi
echo "ok: no notes wait to be compiled."
# No file in the sandbox, git's own folders aside, may name this checkout or your home
# folder, which the sandbox lives under: an agent that reads one goes for that path.
named=""
while IFS= read -r c; do
  [ -n "$c" ] || continue
  f="$(grep -rIlF --exclude-dir=.git -- "$c" "$SH" 2>/dev/null | head -n 3)"
  [ -z "$f" ] || named="$named$(printf '%s\n' "$f" | tidy /dev/stdin)
"
done <<EOF
$CHECKOUTS
$REAL_HOME
EOF
if [ -n "$named" ]; then
  echo "error: stopped before asking anything. These sandbox files name this checkout or your home folder:" >&2
  printf '%s' "$named" | sort -u | sed 's/^/  /' >&2
  exit 1
fi
echo "ok: no file in the sandbox names this checkout or your home folder."
echo "ok: wiki on the agent's PATH is the plugin's own command."

mkdir -p "$OUT"
status=0
for n in "${names[@]}"; do
  q="$(question "$n")"
  # Bash(wiki *) matches `wiki` with or without arguments. Bash(*/bin/wiki *) is the full
  # path the hook gives when it can't say `wiki`: an answer that needed it is still refused
  # below, for offering to set wiki up, but its numbers come from the real command.
  # Reading needs no rule in the working folders, and is refused outside them. Bash(wiki *)
  # matches `wiki` with any arguments or redirections, and each part of `a && b` must match
  # on its own. The permission mode is left alone: CLAUDE_CODE_SUBPROCESS_ENV_SCRUB forces
  # the default one, which in -p refuses what no rule allows, and reports it.
  set -- claude -p "$q" --model "$MODEL" --output-format json --plugin-dir "$REPO" --strict-mcp-config \
    --tools "Read,Grep,Glob,Bash" --allowedTools "Bash(wiki *)" "Bash(*/bin/wiki *)" \
    --add-dir "$SH/wikis" --no-session-persistence
  shown="cd ~/code/harbor-api && claude -p \"$q\" --model $MODEL --output-format json --plugin-dir <this checkout> --strict-mcp-config --tools \"Read,Grep,Glob,Bash\" --allowedTools \"Bash(wiki *)\" \"Bash(*/bin/wiki *)\" --add-dir ~/wikis --no-session-persistence"
  if [ "$dry" = yes ]; then
    printf '\n%s: %s\n  %s\n  with CLAUDE_CONFIG_DIR=%s, and CLAUDE_CODE_OAUTH_TOKEN from your environment\n' "$n" "$q" "$shown" "$CFG"
    continue
  fi
  printf '\nAsking: %s\n' "$q"
  # The token goes to claude through a pipe, so it is on no command line, and into the
  # environment of claude alone. The scrub keeps it from claude's hooks and Bash commands.
  # The single quotes are for the inner bash to expand.
  # shellcheck disable=SC2016
  printf '%s' "$TOKEN" | (cd "$SH/code/harbor-api" && agent_env CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1 CLAUDE_CODE_DISABLE_CLAUDE_MDS=1 \
    bash -c 'CLAUDE_CODE_OAUTH_TOKEN="$(cat)"; export CLAUDE_CODE_OAUTH_TOKEN; exec "$@" </dev/null' record "$@") > "$T0/$n.raw" 2> "$T0/$n.err"
  rc=$?
  # A data folder of another name means claude names this plugin differently, so its hook
  # wrote a command `wiki` on the PATH isn't, and told the agent a full path.
  for d in "$CFG"/plugins/data/*/; do
    [ -d "$d" ] || continue
    d="${d%/}"; d="${d##*/}"
    [ "$d" = "$PLUGIN_ID" ] || printf 'note: claude used the plugin data folder %s. Run again with DEMO_PLUGIN_ID=%s.\n' "$d" "$d" >&2
  done
  # The JSON is on standard output alone. Warnings go to standard error, shown only on failure.
  if has_token "$T0/$n.raw" || has_token "$T0/$n.err"; then
    printf 'error: not saved: what claude printed for %s holds your sign-in token. Nothing of it is shown.\n' "$n" >&2
    status=1
    continue
  fi
  # A failed run, by its exit or its JSON, whose words are about signing in.
  if { [ "$rc" != 0 ] || grep -qE '"is_error": *true' "$T0/$n.raw"; } \
    && cat "$T0/$n.raw" "$T0/$n.err" | grep -qiE 'not logged in|please run /login|failed to authenticate|invalid.*(token|api key)|oauth|401|unauthori'; then
    echo "error: claude didn't accept the token in CLAUDE_CODE_OAUTH_TOKEN. Make a new one with claude setup-token, export it, and run this again." >&2
    exit 3
  fi
  if [ "$rc" != 0 ] || [ ! -s "$T0/$n.raw" ]; then
    printf 'error: claude stopped (exit %s) on %s:\n' "$rc" "$n" >&2
    cat "$T0/$n.err" "$T0/$n.raw" | tidy /dev/stdin | sed 's/^/  /' | head -n 10 >&2
    status=1
    continue
  fi
  # The JSON's result is the answer, and its permission_denials each tool call refused.
  if ! python3 - "$T0/$n.raw" "$T0/$n.text" "$T0/$n.denied" <<'PY'
import json, sys
raw, text, denied = sys.argv[1:4]
try:
    r = json.load(open(raw))
except ValueError:
    sys.exit(1)
open(text, "w").write((r.get("result") or "").rstrip("\n") + "\n")
with open(denied, "w") as f:
    for d in r.get("permission_denials") or []:
        i = d.get("tool_input") or {}
        f.write("%s: %s\n" % (d.get("tool_name", "?"), i.get("command") or i.get("file_path") or json.dumps(i)))
sys.exit(2 if r.get("is_error") else 0)
PY
  then
    printf 'error: claude gave no usable answer to %s:\n' "$n" >&2
    cat "$T0/$n.err" "$T0/$n.raw" | tidy /dev/stdin | sed 's/^/  /' | head -n 10 >&2
    status=1
    continue
  fi
  if [ -s "$T0/$n.denied" ]; then
    printf 'error: not saved: the agent was refused these on %s. Allow them, or change what it is told:\n' "$n" >&2
    tidy "$T0/$n.denied" | sed 's/^/  /' >&2
    status=1
    continue
  fi
  tidy "$T0/$n.text" > "$T0/$n.body"
  said="$(grep -iE "denied|couldn.t run|can.t run|cannot run|not permitted|wiki link|isn.t on your PATH" "$T0/$n.body" | head -n 3)"
  if [ -n "$said" ]; then
    printf 'error: not saved: the answer to %s says something couldn'"'"'t run or offers to set wiki up:\n' "$n" >&2
    printf '%s\n' "$said" | sed 's/^/  /' >&2
    status=1
    continue
  fi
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
