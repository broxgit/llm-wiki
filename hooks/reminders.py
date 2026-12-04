"""PreToolUse hook body for the llm-wiki plugin: hand the session the wiki reminders
that apply to the tool call it is about to make.

The session-start hook writes each session's reminders to <dir>/<session id>.tsv, one
per line: when, kind, pattern, rule, wiki. This reads the tool call on stdin and prints
a hook reply when a reminder matches. Each reminder is given once per session; the
session-start hook clears that record after a compaction or a /clear, and only then,
so they come back when the session no longer remembers them.

  before  the call is refused once, with the rule as the reason, so the agent reads
          the rule before acting. The same call made again goes through.
  on      the rule is added as context, and arrives with the call's result.

  bash    the pattern is text a command the call runs contains: see runs()
  edit    the pattern is a file path, relative to the project folder
  tool    the pattern is a tool's name
In every pattern, * matches anything.

A hook must never break a session, so anything unexpected ends quietly with no reply, and
with a line in hooks.log, which wiki status counts.

With --antigravity <tool|invoke> it is the adapter for Google's Antigravity, which has
no context reply on a tool call. The conversation's rows are in agy-<conversation id>.tsv,
written by wiki.sh's __agy-start. Gemini's tool names are read as Claude's (the docs name
write_to_file, replace_file_content and multi_replace_file_content, with the path in
TargetFile; the app itself was seen to call write_file, with the path in Path), the shape of
the reply is Antigravity's, and every path ends with a reply, since a hook's exit code
is not documented:

  tool    PreToolUse: before is {"decision": "deny", "reason": ...}, once. An on reminder
          is queued in agy-<id>.pending and the call is allowed.
  invoke  PreInvocation: hands over what is queued, once, as a system message, just
          before the model's next step.

Each run adds a line to agy-hooks.log beside the reminders folder.

Two things are logged here too, because they are events the hook sees and an agent
doing them from memory mostly doesn't:

  a read of a wiki page    one line, date,wiki,hit, in the collection's stats.csv, as
                           the MCP server's wiki_read writes it. Once per wiki per
                           session, kept in <session id>.reads beside the reminders.
                           Only a .md file under <collection>/<wiki>/wiki/ counts.
  a handoff (Claude Code)  the Agent or Task tool, or a start_session tool: one row in
                           delegation-log.csv with the result "started". The outcome is
                           added by hand, once the work is checked.
Neither can break the session: a failure is noted in hooks.log, and the call goes on.
"""

import bisect
import functools
import json
import os
import re
import stat
import sys
import tempfile
import time
from urllib.parse import unquote

# Git takes the repository from these before it looks at a folder: a dotfiles setup exports
# GIT_DIR and GIT_WORK_TREE. None reaches the git here, which names the session's project from
# its folder. The same list is in wiki.sh: change them together.
GIT_REPO_VARS = ("GIT_DIR", "GIT_WORK_TREE", "GIT_IMPLICIT_WORK_TREE", "GIT_COMMON_DIR", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY",
                 "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_QUARANTINE_PATH", "GIT_GRAFT_FILE", "GIT_SHALLOW_FILE", "GIT_REPLACE_REF_BASE",
                 "GIT_NAMESPACE", "GIT_CONFIG", "GIT_CONFIG_PARAMETERS", "GIT_PREFIX")
for _k in GIT_REPO_VARS:
    os.environ.pop(_k, None)


def git_safe():
    """safe.bareRepository=explicit for every git started here, after whatever the environment
    carries and so the last word, as wiki.sh adds it: a folder that holds HEAD, objects/ and
    refs/ is then no repository unless it is named."""
    n = os.environ.get("GIT_CONFIG_COUNT", "")
    n = int(n, 10) if re.fullmatch(r"[0-9]+", n) else 0
    if n and os.environ.get("GIT_CONFIG_KEY_%d" % (n - 1), "").lower() == "safe.barerepository" \
            and os.environ.get("GIT_CONFIG_VALUE_%d" % (n - 1)) == "explicit":
        return
    os.environ["GIT_CONFIG_KEY_%d" % n] = "safe.bareRepository"
    os.environ["GIT_CONFIG_VALUE_%d" % n] = "explicit"
    os.environ["GIT_CONFIG_COUNT"] = str(n + 1)


git_safe()

HOOK_LOG_KEEP = 200
HOOK = "pre-tool-use"  # the hook a line in hooks.log names: agy-tool or agy-invoke for Antigravity's


def hook_note(hook, error):
    """A failure this hook caught, as one line in hooks.log in llm-wiki's state folder, the
    line hooks/hook-note.sh writes: UTC time, the hook, an exit code (always 0 here, since
    the hook goes on), and "reminders.py line N: <the exception's name>". Only the name: what
    follows it can quote the input. Written only when hooks.log is a plain file or isn't
    there, never through a link, never into a pipe. Keeps the last 200 lines, trimmed through
    a file made beside it, which goes whatever happens. With no HOME and no XDG_STATE_HOME it
    writes nothing, as hooks/hook-note.sh does. It never fails."""
    tmp = None
    try:
        # expanduser would take the home from the account, which no caller named.
        if not (os.environ.get("XDG_STATE_HOME") or os.environ.get("HOME")):
            return
        # The last line of this file the error passed through.
        tb, line = error.__traceback__, 0
        while tb is not None:
            if tb.tb_frame.f_code.co_filename == __file__:
                line = tb.tb_lineno
            tb = tb.tb_next
        msg = "reminders.py line %d: %s" % (line, type(error).__name__)
        msg = "".join(c if " " <= c <= "~" else "?" for c in msg)[:200]
        # Where the rest of llm-wiki keeps its state: XDG_STATE_HOME as given, else the home's.
        state = os.environ.get("XDG_STATE_HOME") or os.path.join(os.path.expanduser("~"), ".local", "state")
        folder = os.path.join(state, "llm-wiki")
        path = os.path.join(folder, "hooks.log")
        os.makedirs(folder, exist_ok=True)
        fd = os.open(path, os.O_WRONLY | os.O_APPEND | os.O_CREAT | getattr(os, "O_NOFOLLOW", 0) | os.O_NONBLOCK, 0o644)
        with os.fdopen(fd, "a", encoding="ascii") as f:
            if not stat.S_ISREG(os.fstat(f.fileno()).st_mode):
                return
            f.write("%s\t%s\t0\t%s\n" % (time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), hook, msg))
        with open(path, encoding="ascii", errors="replace") as f:
            kept = f.read().splitlines(True)
        if len(kept) > HOOK_LOG_KEEP:
            fd, tmp = tempfile.mkstemp(prefix="hooks.log.", dir=folder)
            with os.fdopen(fd, "w", encoding="ascii", errors="replace") as f:
                f.write("".join(kept[-HOOK_LOG_KEEP:]))
            os.replace(tmp, path)
            tmp = None
    except Exception:
        pass
    finally:
        if tmp:
            try:
                os.unlink(tmp)
            except OSError:
                pass


EDIT_TOOLS = ("Edit", "Write", "NotebookEdit", "MultiEdit")
AGY_TOOLS = {"run_command": "Bash", "write_to_file": "Edit", "replace_file_content": "Edit",
             "multi_replace_file_content": "Edit", "invoke_subagent": "Agent",
             "write_file": "Edit", "edit_file": "Edit",
             "notebook_edit": "NotebookEdit"}  # the docs' names, plus the app's own
READ_TOOLS = ("read_file", "view_file")  # Gemini's, in Antigravity
SAFE = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")


def is_wiki(path):
    """wiki.sh's is_wiki: an index.md, and an AGENTS.md that is the handbook, which its
    "Handbook version N." line says. A handbook that can't be read counts, as it does there.
    The same test is in wiki.sh, internal/routing, hooks/session-start.sh, mcp/server.py and
    extensions/wiki-confluence: change them together. A folder whose AGENTS.md, index.md,
    raw or wiki is a link is not a wiki (code review M24)."""
    if any(os.path.islink(os.path.join(path, p)) for p in ("AGENTS.md", "index.md", "raw", "wiki")):
        return False
    agents = os.path.join(path, "AGENTS.md")
    if not (os.path.isfile(agents) and os.path.isfile(os.path.join(path, "index.md"))):
        return False
    try:
        with open(agents, "rb") as f:
            data = f.read()
    except OSError:
        return True
    for line in data.split(b"\n"):
        # A line ends at a NUL byte, as bash 3.2 reads it.
        line = line.split(b"\0", 1)[0]
        if line.startswith(b"Handbook version ") and line[17:18].isdigit():
            return True
    return False


def glob(text, pattern):
    """Whether the whole text fits the pattern. Only * is special: [ and ? are
    themselves, since a shell command is full of them."""
    return re.fullmatch("(?s)" + ".*".join(re.escape(p) for p in pattern.split("*")), text) is not None


# A bash reminder is a rule a person wrote to reach the agent before a command runs, so a
# command that does the thing while the matcher misses it defeats the rule. The reader below
# takes out only what is surely not run (a quoted heredoc's body, a comment, a quoted string
# of several words) and looks through what runs a command: sh -c, eval, env, sudo and the
# like, $( ), backticks, and a heredoc, a here-string, a pipe or a <( ) a shell reads. What it
# can't read with confidence, such as a quote never closed, is matched as it is, quotes taken
# off: a reminder shown once too often costs a line, and one missed costs the rule. It reads
# any command in time that grows with its length, not faster: the hook has five seconds.
SHELLS = ("sh", "bash", "zsh", "dash", "ksh", "mksh", "ash", "fish", "su")
# Names a shell reads its commands from, after source or .: source /dev/stdin <<EOF.
STDIN = ("/dev/stdin", "/dev/fd/0", "-")
# Programs that run the rest of their command: the options that take a value, and how many
# plain words come before the program they run.
WRAPPERS = {
    "env": ({"-u", "--unset", "-C", "--chdir", "-S", "--split-string"}, 0),
    "command": (set(), 0), "builtin": (set(), 0), "exec": ({"-a"}, 0), "nohup": (set(), 0),
    "time": ({"-f", "-o", "--format", "--output"}, 0),
    "sudo": ({"-u", "-g", "-h", "-p", "-C", "-D", "-r", "-t", "-U", "-T", "--user", "--group", "--host",
              "--prompt", "--chdir", "--close-from", "--role", "--type", "--other-user", "--command-timeout"}, 0),
    "doas": ({"-u", "-C"}, 0), "nice": ({"-n", "--adjustment"}, 0),
    "ionice": ({"-c", "-n", "-p", "-P", "-u", "--class", "--classdata"}, 0),
    "timeout": ({"-s", "--signal", "-k", "--kill-after"}, 1), "stdbuf": ({"-i", "-o", "-e"}, 0),
    "xargs": ({"-I", "-J", "-R", "-n", "-P", "-L", "-d", "-E", "-s", "-a", "--max-args", "--max-procs",
               "--max-lines", "--delimiter", "--arg-file", "--replace", "--eof", "--max-chars"}, 0),
    "caffeinate": ({"-t", "-w"}, 0), "chronic": (set(), 0), "unbuffer": (set(), 0),
    "flock": ({"-w", "-E", "-c", "--timeout", "--wait", "--conflict-exit-code", "--command"}, 1),
}
# find's options that run the program after them.
FIND_RUNS = ("-exec", "-execdir", "-ok", "-okdir")
# Words that may come before a command's program.
KEYWORDS = {"if", "then", "elif", "else", "do", "while", "until", "!", "{", "coproc"}
ASSIGN = re.compile(r"[A-Za-z_][A-Za-z0-9_]*(?:\[[^]]*\])?\+?=")
HEREDOC = re.compile(r"<<(-?)[ \t]*((?:'[^'\n]*'|\"[^\"\n]*\"|\\.|[^\s;&|()<>'\"\\])+)")
OPERATOR = re.compile(r";;&|;;|;&|&&|\|\||\|&|[;|&]")
REDIRECT = re.compile(r"&>>|&>|>>|>\||>&|<&|<>|>|<")
# What a * doesn't reach past: an & that is part of a redirection (2>&1, &>file) is none.
SEPARATOR = re.compile(r"[;|()\n]|(?<![<>])&(?!>)")
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "e": "\x1b", "E": "\x1b", "a": "\a", "b": "\b", "f": "\f", "v": "\v"}
DEEPEST = 8   # strings run as code inside strings run as code, at most
NESTED = 32   # $( ), quotes and ${ } inside each other, at most: past that, the text as it is
REDIR = "\0"  # begins the value of a redirection's word, which is shown but is no command word
VIEWS = 1 << 20  # characters of the views without a command's options, at most, for one command


class _Read:
    """What one reading of a command text found besides its commands."""

    def __init__(self, text):
        self.t, self.n = text, len(text)
        self.unsure = False  # something it couldn't read with confidence
        self.lists = []      # the commands of each $( ), <( ) and >( )
        self.codes = []      # text that is run as code: a backtick's, a (( mistaken for one
        self.fed = []        # (commands, index, text): what a command reads, from a heredoc or a here-string
        self.procs = []      # (commands, index, < or >, the commands inside): a <( ) or >( ) in a command
        self.index = None    # the lines of the text, for finding where a heredoc ends

    def deep(self, level):
        """Whether it nests too deep to read: then the text is matched as it is."""
        if level > NESTED:
            self.unsure = True
            return True
        return False


def _ansi(t, k):
    """The value of the $'...' whose content starts at k, and where its closing quote is."""
    n, buf = len(t), []
    while k < n and t[k] != "'":
        if t[k] != "\\" or k + 1 >= n:
            buf.append(t[k])
            k += 1
            continue
        e = t[k + 1]
        m = None
        if e in "xuU":
            m = re.match(r"[0-9A-Fa-f]{1,%d}" % {"x": 2, "u": 4, "U": 8}[e], t[k + 2:k + 10])
        if m:
            try:
                buf.append(chr(int(m.group(), 16)))
            except (ValueError, OverflowError):
                pass
            k += 2 + len(m.group())
        elif e in "01234567":
            m = re.match(r"[0-7]{1,3}", t[k + 1:k + 4])
            buf.append(chr(int(m.group(), 8) & 0xFF))
            k += 1 + len(m.group())
        elif e == "c" and k + 2 < n:
            buf.append(chr(ord(t[k + 2]) & 0x1F))
            k += 3
        else:
            buf.append(ESCAPES.get(e, e))
            k += 2
    return "".join(buf), k


def _delimiter(word):
    """A heredoc's end word as the shell compares it, and whether it was quoted: a quoted
    one's body is text, an unquoted one's runs its $( ) and backticks."""
    out, k, n, quoted = [], 0, len(word), False
    while k < n:
        c = word[k]
        if c == "\\" and k + 1 < n:
            out.append(word[k + 1])
            k, quoted = k + 2, True
        elif c == "$" and word.startswith("'", k + 1):
            s, k = _ansi(word, k + 2)
            out.append(s)
            k, quoted = k + 1, True
        elif c == "'" or c == '"' or (c == "$" and word.startswith('"', k + 1)):
            s = k + (2 if c == "$" else 1)
            e = word.find(word[s - 1], s)
            e = n if e < 0 else e
            out.append(word[s:e])
            k, quoted = e + 1, True
        else:
            out.append(c)
            k += 1
    return "".join(out), quoted


def _quoted(add, inner):
    """A quoted part of a word: as it is when it holds no space, a placeholder when it does,
    such as a commit message. Its value is kept whole for sh -c and eval. One that holds a
    separator, such as 'feat(auth)', is shown without it, so a * still reaches past it."""
    if re.search(r"\s", inner):
        add('""', inner)
    else:
        add(re.sub(r"[;&|()\n]", "_", inner), inner)


def _arith(r, j, level, command=False):
    """The end of the $(( or (( whose content starts at j. A $( ), a backtick or a quoted
    string in it is read as one, so a ) inside it doesn't end it. A (( at a command's start
    may be a ( ( ) ) instead, so its content is read as code too."""
    t, n, depth, start = r.t, r.n, 0, j
    if r.deep(level):
        return n
    while j < n:
        c = t[j]
        if c == "\\":
            j += 2
        elif t.startswith("$((", j):
            j = _arith(r, j + 3, level + 1)
        elif t.startswith("$(", j):
            sub, j = _scan(r, j + 2, ")", level + 1)
            r.lists.append(sub)
        elif t.startswith("${", j):
            j = _brace(r, j + 2, True, level + 1)
        elif c == "`":
            j = _backtick(r, j, True)
        elif c == '"':
            j = _double(r, j + 1, level + 1)[1]
        elif c == "(":
            depth += 1
            j += 1
        elif c == ")":
            if depth == 0:
                if command:
                    r.codes.append(t[start:j])
                return j + 2 if t.startswith("))", j) else j + 1
            depth -= 1
            j += 1
        else:
            j += 1
    r.unsure = True
    return n


def _backtick(r, i, quoted=False):
    """The end of the backtick substitution at i. Its content is read as code. Inside double
    quotes, \\" is a quote too."""
    t, n, j, buf = r.t, r.n, i + 1, []
    keep = "`\\$\"" if quoted else "`\\$"
    while j < n and t[j] != "`":
        if t[j] == "\\" and j + 1 < n:
            buf.append(t[j + 1] if t[j + 1] in keep else t[j:j + 2])
            j += 2
        else:
            buf.append(t[j])
            j += 1
    if j >= n:
        r.unsure = True
    r.codes.append("".join(buf))
    return j + 1


def _brace(r, j, quoted, level):
    """The end of the ${ whose content starts at j. A $( ) inside it is read. Inside double
    quotes, a single quote in it is only a character."""
    t, n, depth = r.t, r.n, 1
    if r.deep(level):
        return n
    while j < n:
        c = t[j]
        if c == "\\":
            j += 2
        elif c == "'" and not quoted:
            k = t.find("'", j + 1)
            if k < 0:
                r.unsure = True
                return n
            j = k + 1
        elif c == '"':
            j = _double(r, j + 1, level + 1)[1]
        elif t.startswith("$((", j):
            j = _arith(r, j + 3, level + 1)
        elif t.startswith("$(", j):
            sub, j = _scan(r, j + 2, ")", level + 1)
            r.lists.append(sub)
        elif c == "`":
            j = _backtick(r, j, quoted)
        elif t.startswith("${", j):
            depth += 1
            j += 2
        elif c == "}":
            depth -= 1
            j += 1
            if depth == 0:
                return j
        else:
            j += 1
    r.unsure = True
    return n


def _dollar(r, j, end, level, buf):
    """At a $ inside double quotes or an unquoted heredoc's body: reads the $(( )), $( ) or
    ${ } that starts there, past any line continuation between, and returns where it ends."""
    t = r.t
    k = j + 1
    while t.startswith("\\\n", k, end):
        k += 2
    if t.startswith("((", k, end):
        e = _arith(r, k + 2, level + 1)
    elif t.startswith("(", k, end):
        sub, e = _scan(r, k + 1, ")", level + 1)
        r.lists.append(sub)
    elif t.startswith("{", k, end):
        e = _brace(r, k + 1, True, level + 1)
    else:
        e = j + 1
    if buf is not None:
        buf.append(t[j:e])
    return e


def _double(r, j, level):
    """The text of the double-quoted string whose content starts at j, and the end. A $( ) or
    a backtick in it is read for its commands, and its own quotes don't end the string."""
    t, n, buf = r.t, r.n, []
    if r.deep(level):
        return "", n
    while j < n and t[j] != '"':
        c = t[j]
        if c == "\\" and j + 1 < n:
            if t[j + 1] != "\n":
                buf.append(t[j + 1] if t[j + 1] in '"\\$`' else t[j:j + 2])
            j += 2
        elif c == "$":
            j = _dollar(r, j, n, level, buf)
        elif c == "`":
            k = _backtick(r, j, True)
            buf.append(t[j:k])
            j = k
        else:
            buf.append(c)
            j += 1
    if j >= n:
        r.unsure = True
    return "".join(buf), j + 1


def _expand(r, j, end, level):
    """An unquoted heredoc's body from j to end: its $( ), ${ } and backticks run."""
    t = r.t
    while j < end:
        c = t[j]
        if c == "\\":
            j += 2
        elif c == "$":
            j = _dollar(r, j, end, level, None)
        elif c == "`":
            j = _backtick(r, j, True)
        else:
            j += 1


def _lines_of(r):
    """Where each line of the text starts, by what it holds, for finding a heredoc's end in
    one look: plain, and with its leading tabs taken off, for <<-."""
    if r.index is None:
        plain, tabbed = {}, {}
        t, n, j = r.t, r.n, 0
        while j < n:
            k = t.find("\n", j)
            e = n if k < 0 else k
            line = t[j:e - 1] if e > j and t[e - 1] == "\r" else t[j:e]
            plain.setdefault(line, []).append(j)
            tabbed.setdefault(line.lstrip("\t"), []).append(j)
            j = e + 1
        r.index = (plain, tabbed)
    return r.index


def _bodies(r, i, waiting, level):
    """Past the heredoc bodies that start at i. Each is what its command reads, and an
    unquoted one's $( ) and backticks run. A heredoc whose end never comes is not skipped:
    what follows is read as commands."""
    t, n = r.t, r.n
    for end, tabs, quoted, cmds, at in waiting:
        lines = _lines_of(r)[1 if tabs else 0].get(end, ())
        p = bisect.bisect_left(lines, i)
        if p == len(lines):
            return i
        found = lines[p]
        r.fed.append((cmds, at, t[i:found]))
        if not quoted:
            _expand(r, i, found, level)
        k = t.find("\n", found)
        i = n if k < 0 else k + 1
    return i


def _scan(r, i, closer, level=0):
    """The commands of r.t from i, up to the ) that closes it when closer is ")": a list of
    (words, separator), each word (what it shows, its value). Returns it and where it ended."""
    t, n = r.t, r.n
    cmds, words = [], []
    if r.deep(level):
        return cmds, n
    disp, val, has = [], [], False
    redir = here = False  # the word is a redirection's; it is a here-string's
    depth = 0
    cases = []  # for each case the commands are in, the ( depth it began at
    waiting = []  # heredocs: (end, tabs, quoted, commands, index); bodies start at the next line

    def add(d, v=None):
        nonlocal has
        disp.append(d)
        val.append(d if v is None else v)
        has = True

    def at_start():
        return not has and all(v in KEYWORDS for _, v in words)

    def word_end():
        nonlocal disp, val, has, redir, here
        if has:
            v = "".join(val)
            if here:
                r.fed.append((cmds, len(cmds), v))
            if redir or here:
                v = REDIR + v
            elif all(w in KEYWORDS for _, w in words):
                if v == "case":
                    cases.append(depth)
                elif v == "esac" and cases:
                    cases.pop()
            words.append(("".join(disp), v))
        disp, val, has, redir, here = [], [], False, False, False

    def cmd_end(sep):
        nonlocal words
        word_end()
        if words or sep:
            cmds.append((words, sep))
        words = []

    def blanks(k):
        while k < n and t[k] in " \t":
            k += 1
        return k

    while i < n:
        c = t[i]
        if c == "\\":
            if t.startswith("\n", i + 1):
                i += 2
            elif t.startswith("\r\n", i + 1):
                i += 3
            elif i + 1 < n:
                add(t[i + 1])
                i += 2
            else:
                i += 1
        elif c == "\n":
            # After | && or ||, the command goes on on the next line.
            if not (not has and not words and cmds and cmds[-1][1] in ("|", "|&", "&&", "||")):
                cmd_end("\n")
            i += 1
            if waiting:
                i = _bodies(r, i, waiting, level)
                waiting = []
        elif c in " \t\r":
            word_end()
            i += 1
        elif c == "#" and not has:
            k = t.find("\n", i)
            i = n if k < 0 else k
        elif t.startswith("<<<", i):
            word_end()
            i = blanks(i + 3)
            here = True
        elif t.startswith("<<", i):
            m = HEREDOC.match(t, i)
            if m:
                word_end()
                end, quoted = _delimiter(m.group(2))
                waiting.append((end, bool(m.group(1)), quoted, cmds, len(cmds)))
                i = m.end()
            else:
                add("<<")
                i += 2
        elif c == "'":
            k = t.find("'", i + 1)
            if k < 0:
                r.unsure = True
                k = n
            _quoted(add, t[i + 1:k])
            i = k + 1
        elif c == "$" and t.startswith("'", i + 1):
            inner, k = _ansi(t, i + 2)
            if k >= n:
                r.unsure = True
            _quoted(add, inner)
            i = k + 1
        elif c == '"' or (c == "$" and t.startswith('"', i + 1)):
            inner, i = _double(r, i + (2 if c == "$" else 1), level + 1)
            _quoted(add, inner)
        elif c == "`":
            i = _backtick(r, i)
            add("$()", "")
        elif t.startswith("$((", i):
            k = _arith(r, i + 3, level + 1)
            add(t[i:k])
            i = k
        elif t.startswith("$(", i):
            sub, i = _scan(r, i + 2, ")", level + 1)
            r.lists.append(sub)
            add("$()", "")
        elif t.startswith("${", i):
            k = _brace(r, i + 2, False, level + 1)
            add(t[i:k])
            i = k
        elif c in "<>" and t.startswith("(", i + 1):
            word_end()
            sub, i = _scan(r, i + 2, ")", level + 1)
            r.lists.append(sub)
            r.procs.append((cmds, len(cmds), c, sub))
            add(c + "()", "")
            word_end()
        elif c in "<>" or (c == "&" and t.startswith(">", i + 1)):
            # A redirection: it and the word it names are no command words, wherever they are.
            # A file descriptor's number before it is part of it.
            if not (has and "".join(val).isdigit()):
                word_end()
            m = REDIRECT.match(t, i)
            add(m.group())
            redir = True
            i = blanks(m.end())
        elif c == "(":
            if at_start() and t.startswith("((", i):
                k = _arith(r, i + 2, level + 1, command=True)
                add(t[i:k])
                i = k
            else:
                depth += 1
                cmd_end("(")
                i += 1
        elif c == ")":
            word_end()  # an esac before it ends its case first
            if cases and depth == cases[-1]:
                cmd_end(")")  # the end of a case pattern, which no ( opened
            elif depth:
                depth -= 1
                cmd_end(")")
            elif closer == ")":
                cmd_end("")
                return cmds, i + 1
            else:
                cmd_end(")")
            i += 1
        elif c in ";|&":
            m = OPERATOR.match(t, i)
            cmd_end(m.group())
            i = m.end()
        else:
            add(c)
            i += 1
    if closer:
        r.unsure = True  # never closed
    cmd_end("")
    return cmds, n


def _plain(words):
    """A command's words without its redirections."""
    return [w for w in words if not w[1].startswith(REDIR)]


def _shell_code(vals, i, codes):
    """The string a shell given -c runs, from its words after i: what follows -c, --command
    or a group of one-letter options with a c in it, each word its own line. The string may
    start with - or +, and may be joined to the option: -c'git push'."""
    n = len(vals)
    while i < n:
        a = vals[i]
        if a in ("--command", "--session-command") or (a[1:2] != "-" and a[:1] == "-" and a[1:].isalpha() and "c" in a):
            codes.append("\n".join(vals[i + 1:]))
            return
        if a.startswith(("--command=", "--session-command=")) or (a.startswith("-c") and len(a) > 2):
            codes.append("\n".join([a.partition("=")[2] if a.startswith("--") else a[2:]] + vals[i + 1:]))
            return
        i += 1


def _walk(vals, i, starts, codes):
    """From word i: where the programs are, after assignments, keywords and programs that run
    the rest, such as env or sudo, and the code eval, env -S or a shell's -c is given. Whether
    the last program reads commands from its input: a shell, source /dev/stdin, sudo -s."""
    n = len(vals)
    while i < n:
        v = vals[i]
        if v == "coproc" and i + 2 < n and vals[i + 2] == "{":
            i += 3  # coproc NAME { ... }
            continue
        if ASSIGN.match(v) or v in KEYWORDS:
            i += 1
            continue
        starts.append(i)
        name = os.path.basename(v)
        if name == "eval":
            rest = vals[i + 1:]
            codes.append(" ".join(rest[1:] if rest[:1] == ["--"] else rest))
            return False
        if name in SHELLS or name == "flock":
            _shell_code(vals, i + 1, codes)
        if name in SHELLS:
            return True
        if name in ("source", "."):
            return i + 1 < n and vals[i + 1] in STDIN
        if name not in WRAPPERS:
            return False
        takes, plain = WRAPPERS[name]
        shell = False  # sudo -s, sudo -i
        i += 1
        while i < n:
            a = vals[i]
            if a == "--":
                i += 1
                break
            if name == "env" and a == "-":
                i += 1
            elif a.startswith("--"):
                key, eq, value = a.partition("=")
                if name == "env" and key == "--split-string":
                    codes.append(value if eq else (vals[i + 1] if i + 1 < n else ""))
                shell = shell or (name == "sudo" and key in ("--shell", "--login"))
                i += 1 if eq or key not in takes else 2
            elif a.startswith("-") and len(a) > 1:
                step = 1
                for k in range(1, len(a)):
                    if "-" + a[k] in takes:
                        attached = a[k + 1:]
                        if name == "env" and a[k] == "S":
                            codes.append(attached or (vals[i + 1] if i + 1 < n else ""))
                        step = 1 if attached else 2
                        break
                    shell = shell or (name == "sudo" and a[k] in "si")
                i += step
            elif name == "env" and ASSIGN.match(a):
                i += 1
            else:
                break
        if i >= n:
            return shell
        i += plain
    return False


def _programs(vals):
    """The positions of a command's programs, the code it runs, and whether it reads commands
    from its input. find -exec's program counts too."""
    starts, codes = [], []
    reads = _walk(vals, 0, starts, codes)
    if starts and os.path.basename(vals[starts[0]]) == "find":
        for k in [k for k, v in enumerate(vals) if v in FIND_RUNS][:16]:
            _walk(vals, k + 1, starts, codes)
    return starts, codes, reads


def _said(cmds):
    """What a list of commands prints, as near as can be told: their words after the program."""
    out = []
    for words, _ in cmds:
        vals = [v for _, v in _plain(words)]
        starts = _programs(vals)[0]
        out.append(" ".join(vals[starts[-1] + 1 if starts else 0:]))
    return "\n".join(out)


def _piped(cmds, infos, fed, procs):
    """What a shell reads as commands: a pipe's text (echo 'git push' | sh), a heredoc or a
    here-string handed to it, a <( ) it runs (sh <(...), source <(...)), and a pipe into a
    >( ) that is a shell. A { } or ( ) a pipe feeds hands it to each command inside."""
    codes, feeding, held, prev = [], [], None, ""
    for at, (words, sep) in enumerate(cmds):
        starts, _, reads = infos[at]
        vals = [v for _, v in _plain(words)]
        given = fed.get(at, [])
        if prev in ("|", "|&") and (vals[:1] == ["{"] or (not vals and sep == "(")):
            held = feeding
        into = (feeding if prev in ("|", "|&") else []) + (held or []) + given
        mine = procs.get(at, [])
        if not reads:
            reads = any(kind == ">" and _reads(sub) for kind, _, sub in mine)
        if reads and into:
            codes.append("\n".join(into))
        if starts and (os.path.basename(vals[starts[-1]]) in SHELLS + ("source", ".")):
            codes.extend(_said(sub) for kind, _, sub in mine if kind == "<")
        if sep in ("|", "|&"):
            # What a command prints is near its words after the program: echo git -C x push.
            feeding = [] if reads else into + [" ".join(vals[starts[-1] + 1 if starts else 0:])]
        else:
            feeding = []
        if held is not None and (sep not in (";", "(") or vals[-1:] == ["}"]):
            held = None
        prev = sep
    return codes


def _reads(cmds):
    """Whether the first command of a list reads commands from its input: >(sh)."""
    return bool(cmds) and _programs([v for _, v in _plain(cmds[0][0])])[2]


def _skips(words, starts):
    """The command again with the options between its program and the next word left out,
    each way they could be read, so `git -C dir tag -a` fits `git tag -a`. An option's value
    may be the word after it, so `git -v push status` gives `git push status` and `git status`.
    Past 50 options, the last way only."""
    vals = [v for _, v in words]
    shows = [d for d, _ in words]
    out, size = [], 0
    for p in starts[:8]:
        ks, k = [], p + 1
        while k < len(vals):
            a, b = vals[k], vals[k - 1]
            option = a.startswith("-") and len(a) > 1
            value = not option and k - 1 > p and b.startswith("-") and len(b) > 1 and "=" not in b
            if not (option or value):
                break
            k += 1
            if k < len(vals):
                ks.append(k)
        for k in ks[:49] + ks[49:][-1:]:
            view = " ".join([shows[p]] + shows[k:])
            size += len(view)
            if size > VIEWS:
                return out
            out.append(view)
    return out


def _show(cmds):
    return "".join(" ".join(d for d, _ in words) + ("\n" if sep == "\n" else " %s " % sep if sep else "")
                   for words, sep in cmds)


def _loose(text):
    """The text as it is, its quotes and backslashes taken off: for what can't be read."""
    return re.sub(r"[\"'`\\]", "", text)


def _lines(text, depth):
    if depth > DEEPEST:
        return [_loose(text)]
    r = _Read(text)
    cmds = _scan(r, 0, None)[0]
    lists = [cmds] + r.lists
    lines = [_show(c) for c in lists]
    codes = list(r.codes)
    fed, procs = {}, {}
    for cs, at, body in r.fed:
        fed.setdefault(id(cs), {}).setdefault(at, []).append(body)
    for cs, at, kind, sub in r.procs:
        procs.setdefault(id(cs), {}).setdefault(at, []).append((kind, at, sub))
    for cs in lists:
        infos = []
        for words, _ in cs:
            plain = _plain(words)
            info = _programs([v for _, v in plain])
            infos.append(info)
            codes.extend(info[1])
            if len(plain) != len(words):
                lines.append(" ".join(d for d, _ in plain))
            lines.extend(_skips(plain, info[0]))
        codes.extend(_piped(cs, infos, fed.get(id(cs), {}), procs.get(id(cs), {})))
    for code in dict.fromkeys(codes):
        if code.strip():
            lines.extend(_lines(code, depth + 1))
    if r.unsure:
        lines.append(_loose(text))
    return lines


def commands_of(text):
    """The commands a call runs, as lines of words a pattern is matched against, so it is
    matched against commands and not against words about them: the body of a quoted heredoc
    no shell reads, a comment, and what is inside a quoted string of several words, such as a
    commit message, a note or a search pattern, are left out. Quotes are taken off the rest,
    so "git" push is git push. The commands inside are added as lines of their own: a $( ) or
    a backtick, the string a shell is handed with -c, eval's words, and a heredoc, a
    here-string, a pipe or a <( ) a shell reads. So is the command with its redirections left
    out, with the options after its program left out (git -C dir tag -a gives git tag -a), and
    the command a wrapper runs (env, sudo, nohup and the like). What it can't read with
    confidence, such as a quote never closed, is added as it is too: it only ever adds, so a
    reminder is shown when in doubt."""
    return "\n".join(_lines(text, 0))


@functools.lru_cache(maxsize=4)
def _text_of(command):
    """commands_of, once a call, however many reminders it is matched against."""
    try:
        return commands_of(command)
    except Exception:
        # Anything unforeseen: matched as it is.
        return _loose(command)


def _fits(text, pattern):
    """Whether some part of the text fits the pattern, its pieces in order, with no separator
    between one and the next. Each piece's places are found once, and joined to the last end
    before them, so the time grows with the text, never with its square."""
    ends, seps = None, None
    for number, piece in enumerate(pattern.split("*")):
        if not piece:
            continue
        lead = ""
        if piece[:1].isalnum():
            # The first piece may be a program named by its path.
            lead = r"(?<![^\s;&|()/])" if number == 0 else r"(?<![^\s;&|()])"
        found = [m.start() for m in re.finditer("(?=%s%s)" % (lead, re.escape(piece)), text)]
        if ends is not None:
            if seps is None:
                seps = [m.start() for m in SEPARATOR.finditer(text)]
            kept, e, last = [], 0, -1
            for s in found:
                while e < len(ends) and ends[e] <= s:
                    last = ends[e]
                    e += 1
                if last >= 0:
                    k = bisect.bisect_left(seps, last)
                    if k == len(seps) or seps[k] >= s:
                        kept.append(s)
            found = kept
        if not found:
            return False
        ends = [s + len(piece) for s in found]
    return True


def runs(command, pattern):
    """Whether a command the call runs fits a bash pattern. Each piece of the pattern
    that begins with a letter or a digit has to begin a word, so `git*commit` fits
    `git commit` and not `git merge --no-commit`. A * stays inside one command: it
    doesn't reach past a ; && || | or a line break, though the pattern's own text may.
    A pattern that holds a quote or a backslash is matched against the command as typed too."""
    text = _text_of(command)
    if re.search(r"[\"'`\\]", pattern):
        text += "\n" + command
    return _fits(text, pattern)


def matches(kind, pattern, tool, tool_input, cwd):
    if kind == "tool":
        return glob(tool, pattern)
    if kind == "bash":
        command = tool_input.get("command") if tool == "Bash" else None
        return isinstance(command, str) and runs(command, pattern)
    if kind == "edit":
        if tool not in EDIT_TOOLS:
            return False
        path = tool_input.get("file_path") or tool_input.get("notebook_path")
        if not isinstance(path, str) or not path:
            return False
        root = cwd.rstrip("/") + "/" if cwd else ""
        if root and not path.startswith("/"):
            # A path given from the project folder, as Antigravity may: payments/a.go.
            path = os.path.normpath(os.path.join(root, path))
        if root and path.startswith(root):
            # Inside the project, only what is under it counts: against the whole
            # path, "payments/*" would match a folder of that name above the project.
            name = path[len(root):]
            return glob(name, pattern) or glob(name, "*/" + pattern)
        # Outside it, or with no project folder given, the pattern has to fit the path.
        return glob(path, pattern) or (not root and glob(path, "*/" + pattern))
    return False


def hits_for(call, base):
    """The unseen reminders that apply to the call, marked seen. [] when there are none.
    A byte that isn't UTF-8 in a rule becomes U+FFFD, and the rest of the file is kept: read
    strictly, one such byte turned off every reminder of the session. Rows are split at line
    feeds only, so a rule holding another line break, such as U+2028, stays one row."""
    try:
        rows = open(base + ".tsv", encoding="utf-8", errors="replace").read().split("\n")
    except OSError:
        return None
    try:
        seen = set(open(base + ".seen", encoding="utf-8", errors="replace").read().split())
    except OSError:
        seen = set()
    tool = call.get("tool_name") or ""
    tool_input = call.get("tool_input") or {}
    if not isinstance(tool_input, dict):
        tool_input = {}
    cwd = call.get("cwd") or ""
    hits = []
    for number, row in enumerate(rows):
        parts = row.split("\t")
        if len(parts) != 5 or str(number) in seen:
            continue
        when, kind, pattern, rule, wiki = parts
        if matches(kind, pattern, tool, tool_input, cwd):
            hits.append((number, when, rule, wiki))
    if hits:
        # A built-in rule has a row for each command it knows. Given once, it is done
        # for the session: a release that tags and then publishes hears it once.
        given = {rule for _, _, rule, wiki in hits if wiki == "-"}
        done = [number for number, _, _, _ in hits]
        for number, row in enumerate(rows):
            parts = row.split("\t")
            if len(parts) == 5 and parts[4] == "-" and parts[3] in given and number not in done and str(number) not in seen:
                done.append(number)
        # A record that can't be written, such as on a full disk, costs the record, not the
        # reminder: it is still given, and may be given again.
        try:
            with open(base + ".seen", "a", encoding="utf-8") as f:
                f.write("".join("%d\n" % number for number in done))
        except OSError as e:
            hook_note(HOOK, e)
    return hits


def rules_of(hits):
    """One line a rule. A rule given by two patterns in one call is said once. The wiki
    "-" marks a built-in reminder, which comes from the handbook and not from a page."""
    lines = []
    for _, _, rule, wiki in hits:
        source = "the handbook, rules/patterns.md" if wiki == "-" else "the wiki %s, wiki/conventions.md" % wiki
        line = "- %s (from %s)" % (rule, source)
        if line not in lines:
            lines.append(line)
    return "\n".join(lines)


HEADING = "A reminder that applies to the call you just made:\n"


def deny_reason(hits):
    return ("Stopped once, so you read this before the call. It won't stop this call again.\n"
            + rules_of(hits)
            + "\nIf the call already follows this, make the same call again. If it doesn't, change it first.")


def collection_lines(path):
    """[(name, folder, rules)] for each line of a collections file, as wiki.sh's collections_read
    gives them: change the two together. A \\r at a line's end is dropped, and so are comment and
    blank lines, and a line holding a control character other than its tabs, a NUL among them.
    Spaces and tabs at a line's ends are indentation. A line that still holds a tab is split at
    tabs, a run of them counting as one, unless the text before its first tab holds a space: that
    is an old line with a stray tab, split at spaces and tabs alike, as a line with no tab is.
    Every field from the third on is a rule; one starting with # begins a comment, and a # inside a
    rule is kept. Spaces round a comma go, and empty rules. A line with no name or no folder is
    left out. By byte: text that isn't UTF-8 is kept."""
    out = []
    text = open(path, "rb").read().decode("utf-8", "surrogateescape")
    for line in text.split("\n"):
        if line.endswith("\r"):
            line = line[:-1]
        if any((ord(c) < 32 and c != "\t") or c == "\x7f" for c in line):
            continue
        line = line.strip(" \t")
        if line.startswith("#") or not line:
            continue
        rest = []
        fields = re.split(r"\t+", line) if "\t" in line else []
        if fields and " " not in fields[0].strip(" \t"):
            name, folder = fields[0].strip(" \t"), (fields[1].strip(" \t") if len(fields) > 1 else "")
            for r in fields[2:]:
                r = r.strip(" \t")
                if r.startswith("#"):
                    break
                rest.append(r)
        else:
            # No tab, or an old line with a stray one: split at spaces and tabs alike.
            fields = [f for f in re.split(r"[ \t]+", line) if f]
            if len(fields) < 2:
                continue
            name, folder = fields[0], fields[1]
            for r in fields[2:]:
                if r.startswith("#"):
                    break
                rest.append(r)
        rules = ",".join(r.strip(" ") for r in ",".join(rest).split(","))
        rules = ",".join(r for r in rules.split(",") if r).strip(" \t")
        if name and folder:
            out.append((name, folder, rules))
    return out


def collections():
    """The folders holding wikis, as wiki.sh lists them: WIKIS_DIR when set, the default
    collection, then those in the collections file (name, folder, rules per line)."""
    home = os.path.expanduser("~")
    folders = []
    if os.environ.get("WIKIS_DIR"):
        folders.append(os.environ["WIKIS_DIR"])
    folders.append(os.environ.get("LLM_WIKI_DEFAULT_DIR") or os.path.join(home, "wikis"))
    cfg = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.join(home, ".config"), "llm-wiki", "collections")
    try:
        for _, f, _ in collection_lines(cfg):
            folders.append(os.path.join(home, f[2:]) if f.startswith("~/") else f)
    except OSError:
        pass
    out = []
    for f in folders:
        f = os.path.normpath(f)
        if f not in out:
            out.append(f)
    return out


def wiki_of_page(path):
    """(collection folder, wiki name) when the path is a .md file under
    <collection>/<wiki>/wiki/ of a wiki (as is_wiki has it), else None.
    A page that isn't there, such as one the agent guessed at, isn't a lookup."""
    if not isinstance(path, str) or not path.endswith(".md") or not os.path.isfile(path):
        return None
    for candidate in dict.fromkeys((os.path.normpath(path), os.path.realpath(path))):
        for folder in collections():
            for root in dict.fromkeys((folder, os.path.realpath(folder))):
                prefix = root.rstrip("/") + "/"
                if not candidate.startswith(prefix):
                    continue
                parts = candidate[len(prefix):].split("/")
                if len(parts) >= 3 and parts[1] == "wiki":
                    wiki = os.path.join(root, parts[0])
                    if is_wiki(wiki):
                        return root, parts[0]
    return None


def log_lookup(path, record):
    """A read of a wiki page is a lookup: one hit line in the collection's stats.csv,
    once per wiki per session. record is the file that remembers which were logged.
    Without a record we couldn't tell, so nothing is logged rather than a line a read."""
    found = wiki_of_page(path)
    if not found:
        return
    folder, wiki = found
    key = "%s\t%s\n" % (folder, wiki)
    try:
        done = set(open(record, encoding="utf-8", errors="surrogateescape").read().splitlines(True))
    except OSError:
        done = set()
    if key in done:
        return
    try:
        os.makedirs(os.path.dirname(record), exist_ok=True)
        with open(record, "a", encoding="utf-8", errors="surrogateescape") as f:
            f.write(key)
    except OSError:
        return
    csv = os.path.join(folder, "stats.csv")
    try:
        new = not os.path.exists(csv)
        with open(csv, "a", encoding="utf-8", errors="surrogateescape") as f:
            if new:
                f.write("date,wiki,result\n")
            f.write("%s,%s,hit\n" % (time.strftime("%Y-%m-%d", time.gmtime()), wiki))
    except OSError:
        pass


def clean(text, limit=0):
    """A field of the delegation log: no commas or line breaks, cut at limit characters."""
    text = " ".join(str(text or "").replace(",", " ").split())
    return text[:limit].rstrip() if limit else text


def project_of(cwd):
    """The repository's name as the session-start hook finds it: the last part of its
    remote URL, else its folder's name. Outside a repository, the working folder's."""
    import subprocess

    def git(*args):
        try:
            r = subprocess.run(("git", "-C", cwd) + args, capture_output=True, text=True, timeout=2)
            return r.stdout.strip() if r.returncode == 0 else ""
        except Exception:
            return ""

    top = git("rev-parse", "--show-toplevel") if cwd else ""
    if top:
        url = git("config", "--get", "remote.origin.url").rstrip("/")
        if url:
            url = url.rsplit("/", 1)[-1].rsplit(":", 1)[-1]
            return url[:-4] if url.endswith(".git") else url
        return os.path.basename(top)
    return os.path.basename(cwd.rstrip("/")) if cwd else ""


# The lock on a state file that wiki.sh rewrites whole (state_locked there): the folder
# <file>.lock.d, made in one step, waited for up to two seconds, and taken over when it is 30
# seconds old, under <file>.lock.take. wiki delegation log rewrites delegation-log.csv to fill
# in a row this hook began, and a row added here in the middle of that was lost.
LOCK_WAIT = 2.0
LOCK_STALE = 30


def lock_stale(folder):
    try:
        st = os.lstat(folder)
    except OSError:
        return False
    return stat.S_ISDIR(st.st_mode) and time.time() - st.st_mtime >= LOCK_STALE


def lock_drop(folder):
    """Give back a lock folder this process holds: the claim in it, then the folder."""
    try:
        os.unlink(os.path.join(folder, "held"))
    except OSError:
        pass
    os.rmdir(folder)


def lock_clear(folder):
    """Remove a lock folder a killed process left, as dir_clear does in wiki.sh: the claim only
    when it is all there is, since removing it from a folder with more in it makes the folder
    look held again. Raises OSError when the folder is still there."""
    try:
        alone = os.listdir(folder) == ["held"]
    except OSError:
        alone = False
    if alone:
        try:
            os.unlink(os.path.join(folder, "held"))
        except OSError:
            pass
    os.rmdir(folder)


def claim(folder):
    """Make the claim in a lock folder: True when it is this process's. False when it is
    another's, or the folder went before it was made (given back meanwhile): either way a round
    more. A folder whose claim fails is never removed: it may be another's, made a moment ago.
    Raises OSError when no file can be made there."""
    try:
        os.close(os.open(os.path.join(folder, "held"), os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o666))
        return True
    except (FileExistsError, FileNotFoundError):
        return False


def lock_take(path):
    """Hold path's lock, and return its folder; or None when it isn't got in the wait, or
    can't be had here at all: the folder can't be written, or something other than a folder
    is in the lock's place. Never raises, and never waits longer than LOCK_WAIT."""
    folder, take = path + ".lock.d", path + ".lock.take"
    end = time.monotonic() + LOCK_WAIT
    looked = 0
    while True:
        # The folder, then the claim in it, as dir_take does in wiki.sh, whose mkdir can answer
        # yes to two at once (the Rust coreutils): the claim is what one only gets.
        try:
            os.mkdir(folder)
        except FileExistsError:
            pass
        except OSError:
            return None
        else:
            try:
                if claim(folder):
                    return folder
            except OSError:
                return None
        # As wiki.sh does, at once: a folder that can't be written, as in a sandbox, where a
        # lock left there can never be removed, or a file or a link in the lock's place.
        try:
            if not os.access(os.path.dirname(path) or ".", os.W_OK):
                return None
            st = os.lstat(folder)
            if not stat.S_ISDIR(st.st_mode):
                return None
        except OSError:
            pass
        if looked % 10 == 0 and lock_stale(folder):
            # The takeover's folder holds a claim too, as dir_takeover's does in wiki.sh: a
            # Bash command whose mkdir says yes to two at once otherwise held it beside this one.
            got = False
            try:
                os.mkdir(take)
                got = claim(take)
            except OSError:
                if lock_stale(take):
                    try:
                        lock_clear(take)
                    except OSError:
                        pass
            if got:
                try:
                    if lock_stale(folder):
                        lock_clear(folder)
                except OSError:
                    pass
                try:
                    lock_drop(take)
                except OSError:
                    pass
                looked += 1
                # Looked for again at once, but never past the wait: a stale folder that can't be
                # cleared would otherwise take one round more each time.
                if time.monotonic() >= end:
                    return None
                continue
        looked += 1
        if time.monotonic() >= end:
            return None
        time.sleep(0.05)


def log_handoff(call):
    """A handoff starts: one row in the default collection's delegation-log.csv, with
    the result "started". Whether the work was any good is judged later, by hand.

    The row is added under the log's lock. When the lock isn't got in two seconds it is
    added anyway: skipped, the handoff's only record is lost for certain, and added, it is
    lost only if the holder, which a rewrite never keeps that long, rewrites the file after
    all. Two seconds is the most this holds the tool call up."""
    tool_input = call.get("tool_input") or {}
    kind = clean(tool_input.get("description") or tool_input.get("title"), 60) or "handoff"
    cwd = call.get("cwd") or os.environ.get("CLAUDE_PROJECT_DIR") or ""
    project = clean(project_of(cwd)) or "-"
    path = os.path.join(collections()[0], "delegation-log.csv")
    held = lock_take(path)
    try:
        new = not os.path.exists(path) or os.path.getsize(path) == 0
        with open(path, "a", encoding="utf-8", errors="replace") as f:
            if new:
                f.write("date,project,kind,model,effort,result\n")
            f.write("%s,%s,%s,%s,%s,started\n" % (time.strftime("%Y-%m-%d", time.gmtime()), project, kind,
                                                  clean(tool_input.get("model")), clean(tool_input.get("effort"))))
    finally:
        if held:
            try:
                lock_drop(held)
            except OSError:
                pass


def is_handoff(tool):
    return tool in ("Agent", "Task") or tool.endswith("start_session")


def main():
    call = json.load(sys.stdin)
    session = call.get("session_id") or ""
    if not session or not set(session) <= SAFE:
        return
    tool = call.get("tool_name") or ""
    if tool == "Read":
        # A read of a wiki page is a lookup. A tool reminder that names Read still applies.
        try:
            log_lookup(((call.get("tool_input") or {}).get("file_path")), os.path.join(sys.argv[1], session + ".reads"))
        except Exception as e:
            hook_note("pre-tool-use", e)
    hits = hits_for(call, os.path.join(sys.argv[1], session))
    stopped = bool(hits) and any(when == "before" for _, when, _, _ in hits)
    # A call that is stopped once is made again, and that one is the handoff: logged
    # here, it left two rows for one.
    if is_handoff(tool) and not stopped:
        try:
            log_handoff(call)
        except Exception as e:
            hook_note("pre-tool-use", e)
    if not hits:
        return
    if stopped:
        reply = {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": deny_reason(hits)}
    else:
        reply = {"hookEventName": "PreToolUse", "additionalContext": HEADING + rules_of(hits)}
    print(json.dumps({"hookSpecificOutput": reply}))


def workspace_of(call, path):
    """The workspace folder the file is in, else the first. Antigravity may give file:// URLs."""
    folders = []
    for w in call.get("workspacePaths") or []:
        if isinstance(w, str) and w:
            folders.append(unquote(w[7:]) if w.startswith("file://") else w)
    for w in folders:
        if path and path.startswith(w.rstrip("/") + "/"):
            return w
    return folders[0] if folders else ""


def log(state, *fields):
    """One line per run. Best effort: the sandbox may refuse the state folder, so the
    temp folder is the second place."""
    line = "\t".join([time.strftime("%Y-%m-%dT%H:%M:%S")] + [str(f).replace("\t", " ").replace("\n", " ") for f in fields]) + "\n"
    for path in (os.path.join(state, "agy-hooks.log"), os.path.join(tempfile.gettempdir(), "llm-wiki-agy-hooks.log")):
        try:
            if os.path.exists(path) and os.path.getsize(path) > 100000:
                keep = open(path, encoding="utf-8", errors="replace").read().splitlines(True)[-200:]
                open(path, "w", encoding="utf-8", errors="replace").write("".join(keep))
            with open(path, "a", encoding="utf-8", errors="replace") as f:
                f.write(line)
            return
        except OSError:
            continue


def antigravity(event, rdir):
    """The reply for Antigravity, and what to log. Returns (reply, conversation, tool, outcome)."""
    allow = {"decision": "allow"} if event == "tool" else {}
    call = json.load(sys.stdin)
    conv = call.get("conversationId") or ""
    if not conv or not set(conv) <= SAFE:
        return allow, conv, "", "no-conversation"
    base = os.path.join(rdir, "agy-" + conv)
    if event == "invoke":
        pending = base + ".pending"
        try:
            age = time.time() - os.path.getmtime(pending)
            text = open(pending, encoding="utf-8", errors="replace").read()
        except OSError:
            return allow, conv, "", "nothing-queued" if os.path.isdir(rdir) else "no-state"
        os.remove(pending)
        if age > 86400 or not text.strip():
            return allow, conv, "", "dropped-stale"
        return {"injectSteps": [{"systemMessage": {"systemMessage": HEADING + text.rstrip("\n")}}]}, conv, "", "delivered"
    name = (call.get("toolCall") or {}).get("name") or ""
    args = (call.get("toolCall") or {}).get("args") or {}
    tool = AGY_TOOLS.get(name, name)
    path = args.get("TargetFile") or args.get("Path") or args.get("NotebookPath") or ""
    if name in READ_TOOLS:
        try:
            log_lookup(args.get("AbsolutePath") or path, base + ".reads")
        except Exception:
            pass
    tool_input = {"command": args.get("CommandLine"), "file_path": path}
    translated = {"tool_name": tool, "tool_input": tool_input, "cwd": workspace_of(call, path)}
    hits = hits_for(translated, base)
    if hits is None:
        return allow, conv, name, "no-rows" if os.path.isdir(rdir) else "no-state"
    if not hits:
        return allow, conv, name, "no-match"
    if any(when == "before" for _, when, _, _ in hits):
        return {"decision": "deny", "reason": deny_reason(hits)}, conv, name, "deny"
    try:
        with open(base + ".pending", "a", encoding="utf-8", errors="replace") as f:
            f.write(rules_of(hits) + "\n")
    except OSError as e:
        # It can't wait for the next step, so it is given now, the one way a tool call's reply
        # carries words: the call is stopped once, and goes through when made again.
        hook_note(HOOK, e)
        return {"decision": "deny", "reason": deny_reason(hits)}, conv, name, "deny-unqueued"
    return allow, conv, name, "queued"


def run_antigravity(event):
    global HOOK
    HOOK = "agy-" + event
    rdir = sys.argv[1]
    allow = {"decision": "allow"} if event == "tool" else {}
    try:
        reply, conv, tool, outcome = antigravity(event, rdir)
    except Exception as e:
        reply, conv, tool, outcome = allow, "", "", "error: %s" % type(e).__name__
        hook_note("agy-" + event, e)
    print(json.dumps(reply))
    log(os.path.dirname(rdir.rstrip("/")), event, conv, tool, outcome)


try:
    if len(sys.argv) > 3 and sys.argv[2] == "--antigravity":
        run_antigravity("invoke" if sys.argv[3] == "invoke" else "tool")
    else:
        main()
except Exception as e:
    # Noted only when it runs as the hook: a test that imports it has no tool call on stdin.
    if __name__ == "__main__":
        hook_note("pre-tool-use", e)
