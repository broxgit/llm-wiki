# Compile

Read this before any change to `wiki/`, `index.md`, or `log.md`. Ingest, lint, and restructure are all compile work.

## The lock

One session compiles at a time. The lock is the file `.compile-lock` in the wiki root. Git ignores it.

Check for pending files first. Take the lock only when there is something to compile.

1. Read `.compile-lock`. The lock is free if the file is missing, says `free`, or carries a time more than 30 minutes old.
2. If it is free, write one line: `held <token> <UTC time>`. Make up a 6-character token. Write the time as `YYYY-MM-DDTHH:MM:SSZ`.
3. Read the file back. If the token is yours, you hold the lock. If not, another session got there first. Don't compile.
4. When the compile work ends, write `free` if your token is still there. Do this even if the work failed.

`wiki.sh lock <wiki>` does steps 1 to 3, and exits with an error if another session holds the lock. It prints the command for step 4, with your token: free the lock with that command. `--renew` rewrites the time, from the folder that took the lock. From another folder, give it your token: `--renew <token>`. Use them when you have the script.

If you can't get the current time, treat any `held` line as held. If compile work runs past 20 minutes, rewrite the line with a fresh time.

Once you hold the lock, read the last 10 entries of `log.md`.

`index.md` and `log.md` are shared by every compile. Re-read each one right before editing it. Change only the lines you need. Never rewrite either from an earlier read.

## Ingest

Trigger: a pause (the first one after session start included), five notes waiting, or the user says "ingest" or "compile".

With a named source, ingest that source. With none, ingest every pending file in `raw/` in filename order. That is oldest first. A raw file is pending until it is compiled: until an ingest entry in `log.md` names it in a `- source:` line, a page lists it in `sources:`, or, in a wiki from before handbook v24, `wiki/sources/` has a page of the same name, extension aside. Check with `wiki.sh pending <wiki>`. Don't open files to check. Ignore dotfiles.

With fewer than five pending files, compile them one at a time, as in the steps below. With five or more, as after `wiki seed`, compile them as one batch: see [Many files at once](#many-files-at-once).

When a pending file is a newer version of an earlier one, the same document often named `-v2` or `-v3`, the newer one supersedes it. Compile the newer version. In the older one's source page, add a line naming the file that replaced it. Don't merge claims from both versions.

For each source:

1. If it is not in `raw/` yet, capture it first.
2. Read it once, fully. Skip the read if this session wrote it.
3. Update every other wiki page the source affects. Create a new page only if the topic will be referenced again. Before creating one, look for the topic in the other wikis with `wiki.sh find <word>`. If another wiki has it, add to that page or cite it, instead of starting a second copy. If the lesson holds beyond this project, as `AGENTS.md` describes under Ownership, write it in the shared wiki and cite it from here. When a page gains a claim that matters, revise its summary so the index shows it.
4. Where the source disagrees with an existing page, or you doubt a claim, read `rules/conflicts.md` and follow it. Never overwrite silently.
5. If it has `Feedback:` lines, add each to `patterns.md` as `rules/patterns.md` says, with `wiki.sh patterns seen` when you have the script.
6. If it has `Verified:` lines, set each named page's `verified` to the note's `Captured:` date, and its `commit` when the line gives one. Leave a page whose `verified` is already later. A page in another wiki is stamped when that wiki compiles. A note with only such lines needs no topic page, and still gets its `log.md` entry.
7. If it has `Waiting:`, `Due:` or `Done:` lines, read `rules/open.md` and update `open.md` as it says, with `wiki.sh open add` and `wiki.sh open done` when you have the script.
8. If it has `Uses:` or `Unused:` lines, read `rules/dependencies.md` and update `wiki/dependencies.md` as it says, here and in the other repository's wiki.

After the last source, update `index.md` once (`wiki.sh index <wiki>`) and append one entry per source to `log.md`, naming the source in it. That entry is what marks the source compiled. Also stamp any page you confirmed against code during this compile. Then report in one line: pages created, pages updated, corrections, conflicts.

### Many files at once

One file at a time means rewriting the same topic page once per file, and a session that spends its start compiling instead of helping. With five or more pending files:

1. Read them together. `wiki.sh pending <wiki> --show` prints them in one go, oldest first, up to about 150KB. If it says more wait, finish this batch, then run it again for the next.
2. Before writing, plan: group the claims across all the files by topic, and match each topic to an existing page or a new one. A topic only one file touches still goes on a topic page.
3. Write each topic page once, with every file's claims for it, each cited to its file.
4. Steps 4 to 8 above still apply to every file: conflicts, `Feedback:` lines, `Verified:` lines, open items, and `Uses:` lines.
5. Finish as below: `index.md` once, and one `log.md` entry per file.

Files named `*-sync-conflict-*` came from `wiki sync`: this machine's version of a page that another machine changed too, set aside when the two couldn't be joined. The page already holds the other machine's version. Fold in what this one adds, and treat what the two say differently as `rules/conflicts.md` says. Don't put the page back as this file has it. Each such file is a source of its own: one never supersedes another, whatever their names.

Files named `*-seed-*` came from `wiki seed`: a repository's own docs, as its authors wrote them. Read the `seed-00-manifest` note first. It says which repository and commit they came from. Their claims about code are unchecked, so don't stamp `commit` from them, and where two of them disagree, the code decides once you check it.

Last, before you release the lock, count the `ingest` entries in `log.md` that come after the most recent `lint` entry. At 10 or more, read `rules/lint.md` and lint now.

## With nobody watching

`wiki compile <wiki>` hands a compile to an agent with nobody watching; session start does it in the background when `wiki compile on` is set. Its prompt says so. In that run:

- Write only `wiki/`, `data/`, `index.md`, `log.md`, `open.md` and `patterns.md` in your own wiki. Whatever belongs in another wiki goes there as a note, with `wiki.sh capture`.
- Never write `wiki/conventions.md`: every later session is handed its lines. Leave a note that calls for a change there waiting, with no log entry, and say so in your last line. A session with a person compiles it.
- Never resolve a contradiction, merge or delete pages, or restructure. Flag it as `rules/conflicts.md` says.
- A change to anything else gets the run held: nothing syncs until a person has looked.

In a session with a person: when `wiki status` says a wiki's background compile is held, tell the user, and that they clear it with `wiki compile <wiki> --clear` in a terminal once they have looked. Don't run it yourself: from an agent's shell it is refused. A run that failed or ran out of time syncs nothing, and what it changed is put back where git or the history can, with a copy beside its log. Its notes simply wait for the next compile: there is nothing to clear.

## Pages

Suggested subfolders under `wiki/`: `concepts/`, `entities/`, `howto/`, `decisions/`. Add others when a category has three or more pages.

Every page starts with frontmatter:

```yaml
---
title: Short title
summary: One line, under 120 characters. This is what the index shows.
tags: [tag-one, tag-two]
sources: [raw/2026-01-15-093000-example.pdf]
updated: 2026-01-15
verified: 2026-01-15
commit: 3f2a9c1
---
```

- `updated` is the day the page's text last changed.
- `verified` is the day its claims were last confirmed. Set it at ingest. Move it forward when you confirm the page against code. If you confirmed only some of its claims, still move it forward, and mark each claim you could not check with `(not re-checked)`.
- `commit` is the short hash of the owning repository's HEAD on the `verified` day. Include it only when you checked the claim against that repository's code. Leave it out otherwise. Never stamp a commit on a claim nobody checked. In a wiki that covers several repositories, write it as `repository-name@hash`.
- A fact taken from outside, such as a vote, a quote, or a figure, names its source where the claim is stated: a link, or the document and date.
- Dates and times are UTC everywhere: filenames, frontmatter, and the log.
- Quote frontmatter values that contain a colon.
- A project's procedures and tools go in its `wiki/conventions.md`, under `## For agents` and `## Tools`, one line each, each citing its source. Create the page when the first one comes up. A `Tools` line reads `- <name> (<cli|mcp|other>): what it's for`; `wiki.sh start` checks that each `cli` tool is installed. Ones that hold in every project go in the shared wiki's conventions instead.
- A rule that was missed because it wasn't in mind at the moment it applied also gets a line under `## Reminders` on the same page: `` - before bash `git push`: <the rule in one line> ``. The first word is `before` (the call is stopped once, so the agent reads the rule first, and the same call made again goes through) or `on` (the rule arrives with the call's result). The second is `bash` with text a command contains, `edit` with a file path such as `payments/*`, or `tool` with a tool's name. `*` matches anything. A `bash` pattern is matched against the commands a call runs, not the words in it: text in a heredoc, a comment, or a quoted string of several words doesn't count, each word of the pattern has to begin a word of the command (`git*commit` fits `git commit`, not `git merge --no-commit`), and a `*` stays inside one command. Tools that run the plugin's hooks give each reminder once a session, and again after a compaction, today Claude Code. Keep the rule itself in `For agents` or on its page, since other agents read it there. Add a reminder for a rule that was missed, not for every rule. `wiki.sh lint` reports a line it can't read.
- One topic per page.
- A page about current state, such as work in progress or open questions, carries `as_of: YYYY-MM-DD` in its frontmatter and the date in its summary. When the state changes, rewrite it to the new state. Don't append: the log and the sources keep the history.
- Keep pages under roughly 1,500 words. Split larger ones and link the parts.
- Lead with the conclusion. Detail follows.
- Link with relative markdown links: `[Title](../concepts/page.md)`. They work in every tool.
- Every claim traces to a file in `raw/`. Mark anything else `(unsourced)`.
- Filenames are `lowercase-kebab-case.md`. Avoid renames. If one is needed, fix every inbound link and the index in the same change.

## index.md

Grouped by category. One line per page, except the source summaries under `wiki/sources/` that wikis from before v24 have. Those are bookkeeping and stay out of the index; leave them as they are. Skills get a `## Skills` section, one line per `skills/<name>/SKILL.md`, with its description.

```markdown
## Concepts
- [Page title](wiki/concepts/page-title.md): the summary line from its frontmatter
```

After changing pages, run `wiki.sh index <wiki>`. It adds, updates and removes lines from each page's frontmatter, keeps your order and headings, and lists every line it changed. To change an index line, change the page's `summary` and run it again. Never edit a page's line by hand only.

Keep it under 300 lines. Past that, split into one index file per category and make `index.md` a short list of those.

## log.md

Newest entry at the bottom. Append only. `wiki.sh log <wiki> ingest "<title>" --source raw/<file> --created <page> --updated <page> --conflicts <n>` appends a well-formed entry and prints the counts for your one-line report. It also takes `lint` with `--fixed` and `--reported`, and `--corrections` and `--patterns`.

```markdown
## 2026-01-15 ingest: Source title
- source: raw/2026-01-15-093000-source-title.md
- updated: wiki/concepts/page-title.md
- conflicts: 1
```

One entry per source, dated the day of the work and titled with the source's title. The `- source:` line names its file in `raw/`, and marks it compiled. The other lines list wiki pages. `conflicts` counts contradictions flagged. Write it even at zero. Add a `corrections:` line when a source corrected earlier claims, and a `patterns:` line with the number of `Feedback:` lines tallied when there were any. Entry types: `ingest`, `lint`, `restructure`, `resolve`. Captures are not logged. The file in `raw/` is the record. Stamping `verified` and `commit` is not logged either.

## Structured data

Rows do not belong in wiki pages. Records, listings, and metrics go in `data/` as CSV or SQLite. Query them with a tool and return only the rows needed. A wiki page documents each dataset: what it is, its columns, where it came from.
