#!/usr/bin/env bash
# fixtures.sh: a made-up week of work in a demo sandbox, on top of the tour's wikis, so
# that standup, report and open have something to say. build.sh runs it in each sandbox,
# with demo-env.sh sourced, before a tape starts. Everything goes through the wiki command
# where one exists: journal notes, two captured notes, two open items and a few searches.
# The notes are as an agent writes them: wiki capture starts each with its Captured line,
# and none has a heading. What no command makes is written by hand: an uncommitted change
# in the code, for standup's "In progress", and a few Claude Code session transcripts
# under ~/.claude/projects, for report's tokens and page reads. All of it is made up,
# like the tour's wikis.
set -eu
export LLM_WIKI_STYLE=off
# days_ago <n>: the UTC date n days back, on macOS and on Linux.
days_ago() { date -u -v-"$1"d +%Y-%m-%d 2>/dev/null || date -u -d "$1 days ago" +%Y-%m-%d; }

# The journal: today, and the day before.
wiki journal note --day "$(days_ago 1)" --at 15:30 harbor-api "Reviewed merge request 31: asked for errors wrapped with context." >/dev/null
wiki journal note --day "$(days_ago 1)" --at 17:10 harbor-api "Paired on the retry backoff with the on-call engineer." >/dev/null
wiki journal note --at 09:40 harbor-api "Traced slow retries to one customer's endpoint. No fix needed." >/dev/null
wiki journal note --at 11:15 billing "Agreed the invoice event fields with the billing team." >/dev/null

# Two notes an agent saved today, one of them with something it waits on.
note="$(printf 'Billing needs the delivery id on every invoice event.\n\nWaiting: Dana (billing) | confirm the invoice event fields\n' \
  | wiki capture harbor-api invoice-fields | sed -n 's/^captured: \(raw\/[^ ]*\).*/\1/p')"
printf 'Customers with XML payloads: two left. Both have moved to JSON in staging.\n' | wiki capture harbor-api xml-customers >/dev/null
wiki open add harbor-api "Confirm the invoice event fields" --who "Dana (billing)" --from "$note" >/dev/null
wiki open add harbor-api "Turn off XML payloads" --due "$(days_ago 2)" --from "$note" >/dev/null

# One summary shorter than the tour's, so `wiki find invoice` fits the demo's width.
f="$WIKIS_DIR/billing/wiki/concepts/invoice-events.md"
sed 's/^summary: .*/summary: Billing charges per successful delivery, from the delivery.succeeded event./' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
wiki index billing >/dev/null

# Searches, which wiki find logs for the report.
for w in retry postgres invoice; do wiki find "$w" >/dev/null 2>&1 || true; done

# Work in progress in the code.
printf '\nRetries back off from 30 seconds, doubling each time.\n' >> "$HOME/code/harbor-api/README.md"

# Session transcripts: four Claude Code sessions over the week, in harbor-api and billing,
# each with its token counts and a page or two it read from the wikis.
python3 - "$HOME" <<'PY'
import json, os, sys, uuid
from datetime import datetime, timedelta, timezone
home = sys.argv[1]
now = datetime.now(timezone.utc).replace(microsecond=0)
sessions = [
    (4, "harbor-api", ["harbor-api/wiki/decisions/postgres-queue.md"], (41000, 380000, 9200)),
    (2, "harbor-api", ["harbor-api/wiki/concepts/webhook-retries.md", "global/wiki/howto/local-postgres.md"], (56000, 610000, 12800)),
    (1, "billing", ["billing/wiki/concepts/invoice-events.md"], (23000, 190000, 5100)),
    (0, "harbor-api", ["harbor-api/wiki/concepts/payload-limits.md"], (31000, 260000, 7400)),
]
for n, (days, project, pages, (new, cached, out)) in enumerate(sessions):
    sid = str(uuid.UUID(int=n + 1))
    cwd = os.path.join(home, "code", project)
    folder = os.path.join(home, ".claude", "projects", cwd.replace("/", "-"))
    os.makedirs(folder, exist_ok=True)
    t = now - timedelta(days=days, hours=1)
    with open(os.path.join(folder, sid + ".jsonl"), "w") as f:
        for i, page in enumerate(pages):
            use = {"type": "tool_use", "id": "toolu_%d_%d" % (n, i), "name": "Read",
                   "input": {"file_path": os.path.join(home, "wikis", page)}}
            msg = {"id": "msg_%d_%d" % (n, i), "role": "assistant", "content": [use],
                   "usage": {"input_tokens": new // len(pages), "cache_creation_input_tokens": 0,
                             "cache_read_input_tokens": cached // len(pages), "output_tokens": out // len(pages)}}
            stamp = (t + timedelta(minutes=5 * i)).strftime("%Y-%m-%dT%H:%M:%SZ")
            f.write(json.dumps({"type": "assistant", "timestamp": stamp, "cwd": cwd, "sessionId": sid, "message": msg}) + "\n")
            res = {"role": "user", "content": [{"type": "tool_result", "tool_use_id": use["id"], "content": "x" * 4000}]}
            f.write(json.dumps({"type": "user", "timestamp": stamp, "cwd": cwd, "sessionId": sid, "message": res}) + "\n")
PY

# What the week added that setup asks about, such as Claude Code's permissions now that
# ~/.claude exists, kept as it is, so status shows no setup to-do.
t="$(wiki setup --pending 2>/dev/null | sed -n 's/^- //p' | tr '\n' ' ')"
# shellcheck disable=SC2086
[ -z "$t" ] || wiki setup keep $t >/dev/null 2>&1
