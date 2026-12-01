#!/usr/bin/env python3
"""chat.py: replay a recorded answer for a demo, as `chat <name> [--keep N]` in a demo sandbox.

    chat standup --keep 3

Reads scripts/demos/transcripts/<name>.txt, which record.sh wrote from a real Claude Code
session. Shows a caption saying so, then a `>` prompt, and reads the question typed there:
it must be the transcript's question, word for word, or this stops. Then it prints the
recorded answer, as recorded: bold as bold, `code` in a colour, wrapped at word boundaries
to the terminal's width, bullets with a hanging indent. --keep N shows the first N
paragraphs and an ellipsis line when there are more; no word inside them is changed.
At a terminal it then waits for Enter, so a recording ends on the answer.
No agent is called. Standard library only.
"""
import os
import re
import shutil
import sys
import textwrap
import time

HERE = os.path.dirname(os.path.abspath(__file__))
BOLD, UNBOLD = "\033[1m", "\033[22m"
CODE, UNCODE = "\033[36m", "\033[39m"
DIM, UNDIM = "\033[2m", "\033[22m"
STYLE = sys.stdout.isatty() and not os.environ.get("NO_COLOR")


def style(s, on, off):
    return on + s + off if STYLE else s


def load(name):
    path = os.path.join(HERE, "transcripts", name + ".txt")
    head, body = {}, []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            if not body and line.startswith("# "):
                m = re.match(r"# (Question|Recorded) ?:? ?(.*)", line)
                if m and m.group(1) == "Question":
                    head["question"] = m.group(2)
                elif line.startswith("# Recorded "):
                    m = re.search(r"model (\S+?)\.?$", line)
                    head["model"] = m.group(1) if m else ""
                continue
            body.append(line)
    return head, body


def paragraphs(lines):
    out, cur = [], []
    for line in lines:
        if line.strip():
            cur.append(line)
        elif cur:
            out.append(cur)
            cur = []
    if cur:
        out.append(cur)
    return out


def inline(text, state):
    """Turn **bold** and `code` into styles. state carries an open span across lines."""
    out = []
    i = 0
    while i < len(text):
        if text.startswith("**", i):
            state["bold"] = not state["bold"]
            out.append(BOLD if state["bold"] else UNBOLD) if STYLE else None
            i += 2
        elif text[i] == "`":
            state["code"] = not state["code"]
            out.append(CODE if state["code"] else UNCODE) if STYLE else None
            i += 1
        else:
            out.append(text[i])
            i += 1
    return "".join(out)


def visible(text):
    return text.replace("**", "").replace("`", "")


def render(line, width):
    """One markdown line, wrapped at word boundaries, markers left for inline()."""
    m = re.match(r"^(\s*)((?:[-*]|\d+\.)\s+)?(.*)$", line)
    lead, bullet, rest = m.group(1), m.group(2) or "", m.group(3)
    first = lead + bullet
    hang = " " * len(first)
    words = rest.split(" ")
    lines, cur, cur_len = [], first, len(first)
    for w in words:
        wl = len(visible(w))
        if cur_len > len(first if not lines else hang) and cur_len + 1 + wl > width:
            lines.append(cur)
            cur, cur_len = hang + w, len(hang) + wl
        else:
            sep = "" if cur_len == len(first if not lines else hang) else " "
            cur += sep + w
            cur_len += len(sep) + wl
    lines.append(cur)
    return lines


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__.strip())
        return 0 if args else 2
    name, keep = args[0], None
    if len(args) == 3 and args[1] == "--keep":
        keep = int(args[2])
    elif len(args) != 1:
        print("usage: chat <name> [--keep N]", file=sys.stderr)
        return 2
    head, body = load(name)
    question = head.get("question", "")
    paras = paragraphs(body)
    cut = keep is not None and keep < len(paras)
    if cut:
        paras = paras[:keep]

    cols = shutil.get_terminal_size((100, 24)).columns
    width = max(40, min(cols - 4, 118))
    model = head.get("model", "")
    print(style("Recorded from a real Claude Code session%s, replayed. Full answer: scripts/demos/transcripts/%s.txt"
                % (" (" + model + ")" if model else "", name), DIM, UNDIM))
    print()
    sys.stdout.write(style("> ", BOLD, UNBOLD))
    sys.stdout.flush()
    typed = sys.stdin.readline().rstrip("\n")
    if typed.strip() != question.strip():
        print("chat: the question typed isn't the one recorded in %s.txt: %r" % (name, question), file=sys.stderr)
        return 1
    print()
    delay = float(os.environ.get("CHAT_LINE_DELAY", "0.06"))
    state = {"bold": False, "code": False}
    for n, para in enumerate(paras):
        if n:
            print()
        for line in para:
            for out in render(line, width):
                print("  " + inline(out, state))
                sys.stdout.flush()
                time.sleep(delay)
    if cut:
        print()
        print("  …  " + style("(the answer goes on: the full text is in the transcript)", DIM, UNDIM))
    # At a terminal, as in a recording, it waits here instead of handing back to the shell,
    # so the demo ends on the answer, not on a shell's prompt. Enter ends it.
    if sys.stdin.isatty():
        sys.stdin.readline()
    return 0


if __name__ == "__main__":
    sys.exit(main())
