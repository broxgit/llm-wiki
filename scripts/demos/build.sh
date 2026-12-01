#!/usr/bin/env bash
# build.sh: render the terminal demos in docs/assets/ from the tapes beside this script.
#
#   scripts/demos/build.sh                 render every tape with vhs into docs/assets/
#   scripts/demos/build.sh <name>...       only these, such as status-find
#   scripts/demos/build.sh --dry-run       no vhs: run each tape's commands in its sandbox,
#                                          and fail on output the tape doesn't expect
#   scripts/demos/build.sh --dry-run --show   and print what each would put on screen
#   scripts/demos/build.sh --sandbox <dir>  build one demo sandbox in an empty <dir> and keep
#                                          it, to try commands in: source <dir>/demo-env.sh
#
# Each tape gets a sandbox of its own in a temp folder: a HOME with the tour's made-up
# wikis and code at ~/wikis and ~/code, built by `wiki.sh tour`, fixtures.sh's made-up
# week of work, its own settings, no compiled helper and the prompt "$ ". A tape shows
# commands a person types, never the ones an agent runs for them. Its Wait lines say what
# each must print. Nothing on screen may name a real person, folder or address: the dry
# run fails on output that holds this machine's user name, home folder, git email, the
# checkout's path or the temp folder's. Rendering needs vhs (github.com/charmbracelet/vhs).
# Both need python3: fixtures.sh writes transcripts with it, and the dry run runs
# tests/tty_run.py. Works with the bash that ships on macOS (3.2) and on Linux.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
ASSETS="$REPO/docs/assets"
dry=no
keep=""
show=no
names=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry=yes ;;
    --show) show=yes ;;
    --sandbox) [ $# -ge 2 ] || { echo "error: --sandbox needs a folder" >&2; exit 2; }; keep="$2"; shift ;;
    -h | --help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) printf 'error: no option %s. Run: scripts/demos/build.sh --help\n' "$1" >&2; exit 2 ;;
    *) names[${#names[@]}]="$1" ;;
  esac
  shift
done
if [ ${#names[@]} -eq 0 ]; then
  for f in "$HERE"/*.tape; do
    n="${f##*/}"; n="${n%.tape}"
    [ "$n" = settings ] || names[${#names[@]}]="$n"
  done
fi
for n in "${names[@]}"; do
  [ -f "$HERE/$n.tape" ] || { printf 'error: no tape called %s in %s\n' "$n" "$HERE" >&2; exit 2; }
done
if [ "$dry" = no ] && [ -z "$keep" ] && ! command -v vhs >/dev/null 2>&1; then
  printf 'error: rendering needs vhs: https://github.com/charmbracelet/vhs. --dry-run checks the tapes without it.\n' >&2
  exit 2
fi

# What must never be on screen, read before HOME moves. A short user name would match
# ordinary words, so it counts only as a whole word.
REAL_HOME="$HOME"
REAL_USER="${USER:-$(id -un 2>/dev/null || true)}"
REAL_EMAIL="$(git config --global user.email 2>/dev/null || true)"

# The cleanup removes only what mktemp made. If mktemp fails, T would be empty, and the
# trap would remove the folder this was started from.
T0="$(mktemp -d)" || { echo "can't make a temp folder" >&2; exit 2; }
case "$T0" in /*) [ -d "$T0" ] || exit 2 ;; *) exit 2 ;; esac
trap 'rm -rf "$T0"' EXIT
T="$(cd "$T0" && pwd -P)" || exit 2

# sandbox <dir>: a demo's folder: home/ holds the tour's wikis and code, bin/ the wiki
# command, and demo-env.sh the settings a tape sources before it shows anything.
sandbox() {
  local d="$1" h="$1/home" t
  mkdir -p "$d/bin"
  # The tour builds its sandbox in an empty folder: here, the demo's home itself, so the
  # wikis are at ~/wikis and the code at ~/code. Its commits are the tour's own.
  env -u CLAUDE_PLUGIN_ROOT -u XDG_DATA_HOME -u XDG_CACHE_HOME HOME="$h" TMPDIR="$d" LLM_WIKI_NO_GO=1 \
    "$REPO/wiki.sh" tour --dir "$h" >/dev/null 2>&1 || { echo "the tour couldn't build a sandbox in $d" >&2; return 1; }
  printf '#!/bin/sh\nexec %s "$@"\n' "$REPO/wiki.sh" > "$d/bin/wiki"
  # chat: replays a recorded answer from scripts/demos/transcripts/. No agent is called.
  printf '#!/bin/sh\nexec python3 %s "$@"\n' "$HERE/chat.py" > "$d/bin/chat"
  chmod +x "$d/bin/wiki" "$d/bin/chat"
  # The variables are for the demo's shell to expand, so they are in single quotes.
  # shellcheck disable=SC2016
  {
    printf 'export HOME=%q\n' "$h"
    printf 'export WIKIS_DIR="$HOME/wikis" LLM_WIKI_DEFAULT_DIR="$HOME/wikis" XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.state" XDG_DATA_HOME="$HOME/.local/share" TMPDIR="$HOME/tmp"\n'
    printf 'export PATH=%q:"$PATH"\n' "$d/bin"
    printf 'export LLM_WIKI_NO_GO=1 LLM_WIKI_CMD=wiki LLM_WIKI_STYLE=on LLM_WIKI_NO_NOTIFY=1 COLORTERM=truecolor TERM=xterm-256color LANG=en_US.UTF-8 TZ=UTC\n'
    printf 'unset LC_ALL LC_CTYPE XDG_CACHE_HOME LLM_PALETTE LLM_THEME NO_COLOR COLORFGBG CLAUDE_PLUGIN_ROOT CLAUDECODE CLAUDE_CODE_ENTRYPOINT CODEX_SANDBOX CODEX_CI GEMINI_CLI CURSOR_AGENT GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL\n'
    printf 'PS1=%q; PROMPT_COMMAND=""; unset HISTFILE\n' '$ '
    printf 'cd "$HOME" && echo demo-ready\n'
  } > "$d/demo-env.sh"
  # Settled before the demo: git's name for the sandbox, every setup question answered as
  # it is, so status shows the wikis and not setup's to-do, and fixtures.sh's made-up
  # week of work, so standup, report and open have something to say.
  (
    # shellcheck disable=SC1091
    . "$d/demo-env.sh" >/dev/null
    printf '[user]\n\tname = Demo\n\temail = demo@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$HOME/.gitconfig"
    mkdir -p "$TMPDIR"
    t="$(wiki setup --pending 2>/dev/null | sed -n 's/^- //p' | tr '\n' ' ')"
    # shellcheck disable=SC2086
    [ -z "$t" ] || wiki setup keep $t >/dev/null 2>&1
    "$HERE/fixtures.sh"
  ) || return 1
}

# steps <tape>: the tape's commands and what each must print, with settings.tape put in
# where it is sourced: a line "cmd<TAB>text" for each command typed and entered, and
# "wait<TAB>regex" for each Wait. Commands typed while hidden count too.
steps() {
  awk -v here="$HERE" '
    function line(s,   q, t) {
      if (s ~ /^Source /) { f = here "/" substr(s, 8); gsub(/"/, "", f); while ((getline l < f) > 0) line(l); close(f); return }
      if (s ~ /^Type /) {
        t = substr(s, 6); q = substr(t, 1, 1)
        if (q == "\"" || q == "`") { t = substr(t, 2); sub(q "[ \t]*$", "", t) }
        typed = typed t; return
      }
      if (s ~ /^Enter/) { print "cmd\t" typed; typed = ""; return }
      if (s ~ /^Wait/) {
        t = s; sub(/^Wait[^ ]* +\//, "", t); sub(/\/[ \t]*$/, "", t); gsub(/\\\//, "/", t)
        print "wait\t" t
      }
    }
    { line($0) }' "$1"
}

# dry <name>: run a tape's commands one after another in one shell, as vhs would, and
# check each Wait against what the commands since the last one printed.
dry() {
  local n="$1" d="$T/$1" kind text out=0 fails=0 pat chat=""
  sandbox "$d" || return 1
  : > "$d/script.sh"
  : > "$d/waits"
  while IFS="$(printf '\t')" read -r kind text; do
    case "$kind" in
      cmd)
        # What a tape types after starting `chat` is the question at chat's prompt, so it
        # goes to chat's input, not to the shell.
        if [ -n "$chat" ]; then
          printf 'printf "%%s\\n" %q | { %s; }\n' "$text" "$chat" >> "$d/script.sh"
          chat=""
        else
          case "$text" in
            chat\ * | *[\;\&]\ chat\ * | *"&& chat "*) chat="$text" ;;
            *) printf '%s\n' "$text" >> "$d/script.sh" ;;
          esac
        fi
        ;;
      wait)
        [ -z "$chat" ] || { printf '%s </dev/null\n' "$chat" >> "$d/script.sh"; chat=""; }
        out=$((out + 1))
        printf 'echo "@@wait %d"\n' "$out" >> "$d/script.sh"
        printf '%s\t%s\n' "$out" "$text" >> "$d/waits"
        ;;
    esac
  done <<EOF
$(steps "$HERE/$n.tape")
EOF
  # At a pseudo-terminal, as in vhs: some commands print less when they can see a person,
  # and the styles are taken off again before the checks.
  (cd "$d" && python3 "$REPO/tests/tty_run.py" --timeout 300 -- bash ./script.sh </dev/null) 2>&1 \
    | LC_ALL=C sed "s/$(printf '\033')\[[0-9;?]*[A-Za-z]//g" > "$d/screen"
  while IFS="$(printf '\t')" read -r kind text; do
    # What was printed between the last wait and this one.
    if awk -v k="$kind" '/^@@wait / { w = $2; next } w == k - 1 { print }' "$d/screen" | grep -Eq -- "$text"; then
      printf 'ok    %s: /%s/\n' "$n" "$text"
    else
      printf 'FAIL  %s: nothing printed /%s/\n' "$n" "$text"
      fails=$((fails + 1))
    fi
  done < "$d/waits"
  for pat in "$T" "$REPO" "$REAL_HOME" "$REAL_EMAIL"; do
    [ -n "$pat" ] || continue
    if grep -qF -- "$pat" "$d/screen"; then
      printf 'FAIL  %s: the screen shows a real path or address:\n' "$n"
      grep -F -- "$pat" "$d/screen" | sed 's/^/        /' | head -n 3
      fails=$((fails + 1))
    fi
  done
  if [ -n "$REAL_USER" ] && grep -qw -- "$REAL_USER" "$d/screen"; then
    printf 'FAIL  %s: the screen shows the user name %s\n' "$n" "$REAL_USER"
    fails=$((fails + 1))
  fi
  [ "$fails" = 0 ] && printf 'ok    %s: nothing personal on screen\n' "$n"
  [ "$show" = no ] || { printf -- '----- %s\n' "$n"; grep -v '^@@wait ' "$d/screen"; printf -- '-----\n'; }
  [ "$fails" = 0 ]
}

# render <name>: run vhs in the tape's sandbox, and move the result into docs/assets.
render() {
  local n="$1" d="$T/$1" out size
  sandbox "$d" || return 1
  cp "$HERE/$n.tape" "$HERE/settings.tape" "$d/"
  out="$(sed -n 's/^Output //p' "$HERE/$n.tape" | head -n 1)"
  (cd "$d" && vhs "$n.tape") || { echo "vhs failed on $n.tape" >&2; return 1; }
  mkdir -p "$ASSETS"
  mv "$d/$out" "$ASSETS/$out"
  size="$(wc -c < "$ASSETS/$out" | tr -d ' ')"
  printf 'wrote docs/assets/%s, %d KB\n' "$out" $((size / 1024))
  [ "$size" -le 1048576 ] || printf 'warning: docs/assets/%s is over 1 MB. Shorten the tape, or lower its Framerate.\n' "$out" >&2
}

if [ -n "$keep" ]; then
  case "$keep" in /*) ;; *) keep="$PWD/$keep" ;; esac
  [ ! -e "$keep" ] || [ -z "$(ls -A "$keep" 2>/dev/null)" ] || { echo "error: $keep isn't empty" >&2; exit 2; }
  sandbox "$keep" || exit 1
  printf 'A demo sandbox is ready. To use it: source %s/demo-env.sh\n' "$keep"
  exit 0
fi
status=0
for n in "${names[@]}"; do
  if [ "$dry" = yes ]; then dry "$n" || status=1; else render "$n" || status=1; fi
done
exit "$status"
