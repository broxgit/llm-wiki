---
description: Write your standup from commits, journal entries and wiki notes
argument-hint: "[--since week] [--format summary|detailed] [--only GLOB] [--exclude GLOB]"
allowed-tools: Bash
---

Raw activity from `wiki.sh standup [options]`:

!`"${CLAUDE_PLUGIN_ROOT}/wiki.sh" standup`

If the user gave options ($ARGUMENTS) and the output above doesn't show them used, run `wiki.sh standup` again with them and use that output instead: each option its own word, and any value that has a space or a `*` in single quotes, as in `--only '*foo*'`.

Write it up as the Reports section of `rules/journal.md` says, in the format the output names. Read that file from this session's wiki if you haven't this session. Don't paste the raw output.
