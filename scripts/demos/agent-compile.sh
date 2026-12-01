#!/usr/bin/env bash
# agent-compile.sh: the demo's stand-in for an agent turning one waiting note into a page.
# An agent does this at a pause, as the handbook's rules/compile.md says: take the lock,
# write the page, bring index.md up to date, log what came in, release, and sync. The
# capture-compile demo runs it off screen, between its two scenes, in its sandbox. It
# prints nothing, so the next scene starts clean.
#
#   agent-compile.sh <wiki> <note slug> <page path> <title> <summary> <body>
set -eu
wiki="$1" slug="$2" page="$3" title="$4" summary="$5" body="$6"
dir="$WIKIS_DIR/$wiki"
note=""
for f in "$dir"/raw/*-"$slug".md; do [ ! -f "$f" ] || note="raw/${f##*/}"; done
[ -n "$note" ] || { echo "no note called *-$slug.md in $dir/raw" >&2; exit 1; }
today="$(date -u +%Y-%m-%d)"
token="$(wiki lock "$wiki" --as demo | sed -n 's/.*token \([A-Za-z0-9_-]*\).*/\1/p' | head -n 1)"
mkdir -p "$dir/$(dirname "$page")"
cat > "$dir/$page" <<EOF
---
title: $title
summary: $summary
tags: [decisions]
sources: [$note]
updated: $today
verified: $today
---

# $title

$body [$note]
EOF
wiki index "$wiki" >/dev/null
wiki log "$wiki" ingest "$title" --source "$note" --created "$page" >/dev/null
if [ -n "$token" ]; then wiki lock "$wiki" --release "$token" >/dev/null; else wiki lock "$wiki" --release >/dev/null; fi
wiki sync "$wiki" -m "$wiki: compile" >/dev/null 2>&1 || true
