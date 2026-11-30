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


def hook_note(hook, error):
    """A failure this hook caught, as one line in hooks.log in llm-wiki's state folder, the
    line hooks/hook-note.sh writes: UTC time, the hook, an exit code (always 0 here, since
    the hook goes on), and "reminders.py line N: <the exception's name>". Only the name: what
    follows it can quote the input. Written only when hooks.log is a plain file or isn't
    there, never through a link, never into a pipe. Keeps the last 200 lines, trimmed through
    a file made beside it, which goes whatever happens. It never fails."""
    tmp = None
    try:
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
             "write_file": "Edit"}  # the docs' names, plus the app's own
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


SHELLS = ("sh", "bash", "zsh", "dash", "ksh")
BREAKS = ";&|()\n"


def commands_of(text, depth=0):
    """The command text with what isn't run taken out, so a pattern is matched against
    commands and not against words about them: the body of a heredoc, a comment, and
    what is inside a quoted string of several words, such as a commit message, a note
    or a search pattern. A quoted string of one word is an argument and stays. So does
    the string a shell is handed with -c, or eval, and a $( ) inside double quotes:
    those are run. Anything it can't read is left as it is: it only ever takes out."""
    out, words, word, i, n = [], [], "", 0, len(text)
    waiting = []  # heredoc ends, to skip from the next line break

    def close():
        nonlocal word
        if word:
            words.append(word)
            word = ""

    while i < n:
        c = text[i]
        if c == "\\" and i + 1 < n:
            if text[i + 1] == "\n":
                out.append(" ")
                close()
            else:
                out.append(text[i:i + 2])
                word += text[i + 1]
            i += 2
        elif c == "\n":
            close()
            words = []
            out.append(c)
            i += 1
            while waiting:
                end, tabs = waiting.pop(0)
                while i < n:
                    j = text.find("\n", i)
                    line = text[i:] if j < 0 else text[i:j]
                    i = n if j < 0 else j + 1
                    if (line.lstrip("\t") if tabs else line) == end:
                        break
        elif c == "#" and not word:
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif text.startswith("<<", i) and not text.startswith("<<<", i):
            m = re.match(r"<<(-?)[ \t]*(?:'([^'\n]*)'|\"([^\"\n]*)\"|\\?([\w.-]+))", text[i:])
            if not m:
                out.append("<<")
                i += 2
                continue
            waiting.append((next(g for g in m.groups()[1:] if g is not None), bool(m.group(1))))
            close()
            i += m.end()
        elif c in "'\"":
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if c == '"' and text[j] == "\\" else 1
            if j >= n:
                out.append(text[i:])
                break
            inner = text[i + 1:j]
            first = os.path.basename(words[0]) if words else ""
            shell = not word and words and depth < 3 and (
                first == "eval" or (first in SHELLS and re.fullmatch(r"-[a-z]*c", words[-1]) is not None))
            if shell:
                out.append(" ; " + commands_of(inner, depth + 1) + " ; ")
            elif not re.search(r"\s", inner):
                out.append(text[i:j + 1])
                word += inner
            else:
                out.append(c)
                if c == '"' and depth < 3:
                    for sub in re.findall(r"\$\(([^()]*)\)|`([^`]*)`", inner):
                        out.append(" ; " + commands_of(sub[0] or sub[1], depth + 1) + " ; ")
                out.append(c)
                word += "x"
            i = j + 1
        elif c in " \t":
            close()
            out.append(c)
            i += 1
        elif c in BREAKS:
            close()
            words = []
            out.append(c)
            i += 1
        else:
            word += c
            out.append(c)
            i += 1
    return "".join(out)


def runs(command, pattern):
    """Whether a command the call runs fits a bash pattern. Each piece of the pattern
    that begins with a letter or a digit has to begin a word, so `git*commit` fits
    `git commit` and not `git merge --no-commit`. A * stays inside one command: it
    doesn't reach past a ; && || | or a line break, though the pattern's own text may."""
    try:
        text = commands_of(command)
    except Exception:
        text = command
    parts = []
    for number, piece in enumerate(pattern.split("*")):
        lead = ""
        if piece[:1].isalnum():
            # The first piece may be a program named by its path.
            lead = r"(?<![^\s;&|()/])" if number == 0 else r"(?<![^\s;&|()])"
        parts.append(lead + re.escape(piece))
    try:
        return re.search(r"[^;&|()\n]*".join(parts), text) is not None
    except re.error:
        return False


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
        if root and path.startswith(root):
            # Inside the project, only what is under it counts: against the whole
            # path, "payments/*" would match a folder of that name above the project.
            name = path[len(root):]
            return glob(name, pattern) or glob(name, "*/" + pattern)
        # Outside it, or with no project folder given, the pattern has to fit the path.
        return glob(path, pattern) or (not root and glob(path, "*/" + pattern))
    return False


def hits_for(call, base):
    """The unseen reminders that apply to the call, marked seen. [] when there are none."""
    try:
        rows = open(base + ".tsv", encoding="utf-8").read().splitlines()
    except OSError:
        return None
    try:
        seen = set(open(base + ".seen", encoding="utf-8").read().split())
    except OSError:
        seen = set()
    tool = call.get("tool_name") or ""
    tool_input = call.get("tool_input") or {}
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
        with open(base + ".seen", "a", encoding="utf-8") as f:
            f.write("".join("%d\n" % number for number in done))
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
        done = set(open(record, encoding="utf-8").read().splitlines(True))
    except OSError:
        done = set()
    if key in done:
        return
    try:
        os.makedirs(os.path.dirname(record), exist_ok=True)
        with open(record, "a", encoding="utf-8") as f:
            f.write(key)
    except OSError:
        return
    csv = os.path.join(folder, "stats.csv")
    try:
        new = not os.path.exists(csv)
        with open(csv, "a", encoding="utf-8") as f:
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
        with open(path, "a", encoding="utf-8") as f:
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
        # Not a tool the reminders cover; a read of a wiki page is a lookup.
        log_lookup(((call.get("tool_input") or {}).get("file_path")), os.path.join(sys.argv[1], session + ".reads"))
        return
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
                keep = open(path, encoding="utf-8").read().splitlines(True)[-200:]
                open(path, "w", encoding="utf-8").write("".join(keep))
            with open(path, "a", encoding="utf-8") as f:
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
            text = open(pending, encoding="utf-8").read()
        except OSError:
            return allow, conv, "", "nothing-queued" if os.path.isdir(rdir) else "no-state"
        os.remove(pending)
        if age > 86400 or not text.strip():
            return allow, conv, "", "dropped-stale"
        return {"injectSteps": [{"systemMessage": {"systemMessage": HEADING + text.rstrip("\n")}}]}, conv, "", "delivered"
    name = (call.get("toolCall") or {}).get("name") or ""
    args = (call.get("toolCall") or {}).get("args") or {}
    tool = AGY_TOOLS.get(name, name)
    path = args.get("TargetFile") or args.get("Path") or ""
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
    with open(base + ".pending", "a", encoding="utf-8") as f:
        f.write(rules_of(hits) + "\n")
    return allow, conv, name, "queued"


def run_antigravity(event):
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
