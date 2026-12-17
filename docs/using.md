# Using it

Once it's set up, you mostly just work. The agent checks the wiki, saves what matters, and keeps the pages tidy without being asked. This page covers what it does, what you can ask for, and the extras.

The one command worth knowing is `wiki status`. It lists your wikis, says what's waiting, and ends with a to-do list, each item with its fix.

Commands are written as `wiki <command>`. From a clone without the link, that's `./wiki.sh <command>`.

## Contents

**[Everyday use](#everyday-use)**: what you say and what the agent does on its own.
[What to say](#what-to-say) ·
[What the agent does on its own](#what-the-agent-does-on-its-own) ·
[The tour](#the-tour) ·
[Where things live](#where-things-live) ·
[Browsing in Obsidian](#browsing-in-obsidian) ·
[Typing a note yourself: the inbox](#typing-a-note-yourself-the-inbox) ·
[Wikis without git](#wikis-without-git) ·
[Several sessions at once](#several-sessions-at-once) ·
[Tips](#tips)

**[Engineering workflows](#engineering-workflows)**: repositories, teams and the habits of a codebase.
[Many repositories](#many-repositories) ·
[Starting a session in a folder of clones](#starting-a-session-in-a-folder-of-clones) ·
[Work and personal collections](#work-and-personal-collections) ·
[Start a wiki from a repository's docs](#start-a-wiki-from-a-repositorys-docs) ·
[Bring in Claude Code's own memory](#bring-in-claude-codes-own-memory) ·
[Project procedures and tools](#project-procedures-and-tools) ·
[Reminders](#reminders) ·
[Stop repeating yourself](#stop-repeating-yourself) ·
[Team skills](#team-skills) ·
[What a message finds](#what-a-message-finds) ·
[Hand work to cheaper models](#hand-work-to-cheaper-models) ·
[Living with your other tools](#living-with-your-other-tools)

**[Journal and reports](#journal-and-reports)**: what you did, and whether the wikis pay off.
[Work journal and standups](#work-journal-and-standups) ·
[Fill in past days](#fill-in-past-days) ·
[Journal settings](#journal-settings) ·
[Is it paying off?](#is-it-paying-off) ·
[Weekly report](#weekly-report) ·
[Help improve llm-wiki](#help-improve-llm-wiki)

**[Settings](#settings)**: changing how it's set up on this machine.
[Tab completion](#tab-completion) ·
[Background compile](#background-compile) ·
[The compiled helper](#the-compiled-helper)

**[All commands](#all-commands)**: every command `wiki --help` lists, grouped by what it's for.

## Everyday use

This part is for anyone who uses llm-wiki: what to say, what happens without you, and where your wikis are. Most days you need no command at all. When you want to know where things stand, run `wiki status`.

![wiki status listing three wikis and the notes waiting in each, then wiki find invoice finding a page, a mention and a waiting note across two wikis](assets/status-find.gif)

### What to say

| Say | What happens |
|---|---|
| Nothing | The agent checks the wiki before answering, and saves decisions and findings at stopping points. |
| "Save this" | Saves what you just pointed at as a note now. |
| "Save this session" | Saves everything this session established. Plugin: `/llm-wiki:save`; Antigravity, Codex and Cursor: the `wiki-save` skill. |
| "Ingest" or "compile" | Turns waiting notes into pages now. Plugin: `/llm-wiki:compile`; Antigravity, Codex and Cursor: the `wiki-compile` skill. |
| "Lint" | Health check: broken links, stale pages, duplicates, open questions. |
| "Don't save that", "off the record" | Leaves that one thing out. |
| "Leave the wiki alone" | No wiki writes until you say otherwise. |
| "What did I do yesterday?", "Give me my standup" | A standup from your commits, journal and notes. Plugin: `/llm-wiki:standup`; Antigravity, Codex and Cursor: the `wiki-standup` skill. |
| "What needs attention?" | What `wiki status` shows, read out to you. Plugin: `/llm-wiki:status`; Antigravity, Codex and Cursor: the `wiki-status` skill. |
| "Walk me through setup" | The agent goes through each setting with you in the chat. Plugin: `/llm-wiki:setup`; Antigravity, Codex and Cursor: the `wiki-setup` skill. See [Settings](#settings). |
| "Seed a wiki from this repo's docs" | Starts the repository's wiki from its README, `docs/` and decision records, so it isn't empty on day one. See [Start a wiki from a repository's docs](#start-a-wiki-from-a-repositorys-docs). |
| "Backfill my journal" | Fills in past days from earlier sessions. See [Fill in past days](#fill-in-past-days). |
| "That belongs in the billing-api wiki" | Moves knowledge to the wiki that owns it, after asking. |
| "Give me the llm-wiki tour" | A hands-on walk through the features, on a made-up project. See [The tour](#the-tour). Plugin: `/llm-wiki:tour`; Antigravity, Codex and Cursor: the `wiki-tour` skill. |

### What the agent does on its own

- **Query.** It checks the wikis before answering anything they might cover.
- **Capture.** It saves a note when the conversation produces a decision, direction from you, an established or corrected fact, a solved problem, or a research finding. It doesn't log finished work, since the code and git history already hold that. It captures at stopping points, about one or two notes an hour in a long session.
- **Compile.** It turns waiting notes into wiki pages at a pause, and as soon as five are waiting in one wiki. Your request comes first: notes waiting when a session starts are compiled after the agent has answered you, at the first pause. It never stops work in progress to compile.
- **Lint.** It runs a health check once 10 compiles have passed since the last one.

It tells you briefly what it wrote. It asks before resolving a contradiction or merging, deleting, or restructuring pages. If it doubts a fact you gave it, it files the fact, marks it with a `Check` line, and says so.

**Stale knowledge.** Each page records when its claims were last confirmed and, for claims about code, the commit. Before the agent writes code or publishes something that depends on a page, it checks the page against the code or the cited source, when that's at hand, and files a correction if the page is wrong. When it answers from a page more than 90 days old that it couldn't check, it says when the page was last verified. `wiki stale` lists those pages.

### The tour

Ask your agent for the tour and it shows you what llm-wiki does for you, on a made-up project: a new session that already knows why, a stale fact caught against the code, a decision kept without you writing it down, and a repeated correction turned into a rule. Those four take about 10 minutes. The rest covers your other projects, your standup and your real setup. Say "skip", "next" or "stop" whenever you like, or ask for one topic.

Any agent that can run commands can do it. If it doesn't know the tour, say:

```
Run `wiki tour` and follow what it prints.
```

It all happens in a sandbox in your cache folder, `~/.cache/llm-wiki/tour`, with its own wikis, code and settings, so your wikis and tips aren't touched. Only the last chapter looks at your real setup, it only reads, and it ends with what would help you most. The sandbox stays between sessions, so you can pick up later. `wiki tour --clean` removes it, and `--dir` puts it somewhere else if your agent can't write to your cache folder.

The desktop app's Chat tab can't take the tour, because it can't run commands.

### Where things live

```
~/wikis/                 Your collection: every wiki, in one git repository unless you chose otherwise.
  global/                The shared wiki: tooling, conventions, glossary.
  billing-api/           One wiki per project, named after its repository.
    raw/                 Notes and sources as captured. Never edited.
    wiki/                The compiled pages.
    index.md             One line per page. Sessions read this first.
  inbox/                 Notes you type yourself, for the shared wiki. wiki obsidian makes it.
  journal/               Your work journal. Stays on this machine.
  delegation.md          Your handoff preferences. Stays on this machine.
```

Every wiki is plain markdown. Read pages in any editor, on GitHub, or in Obsidian. To find something from a terminal, `wiki find <word>` searches every wiki's index, then page text, then the notes not compiled yet:

```
$ wiki find "job queue"
billing-api:
  waiting to be compiled:
    raw/2026-12-01-142001-queue-decision.md: We chose Postgres for the job queue: one less service to run.
```

### Browsing in Obsidian

Setting it up for the first time? [llm-wiki in Obsidian](obsidian.md) has the steps in order. The sections here say how each piece works.

`wiki obsidian` sets up one vault over the whole collection and opens it. The first time, Obsidian has to be shown the folder: choose "Open folder as vault" and pick your wikis folder. After that the command opens it. `--no-open` writes the settings and stops.

It writes the vault's starter settings to `.obsidian/app.json`, unless that file already has settings of yours, in which case it prints them for you to copy:

- Links are plain relative markdown links, not `[[wikilinks]]`, so lint can check them.
- A pasted image goes in an `attachments` folder beside the page, inside the wiki, where sync picks it up.
- Raw notes are left out of search and the graph, which they would crowd. They stay in the file list. To see them everywhere, clear "Excluded files" in Obsidian's Files and links settings.

The settings stay on each machine, since git ignores `.obsidian/`, so run it once on each.

Agents maintain the pages, so read in Obsidian and ask an agent for changes. Nothing you do there breaks a wiki, but a change you type has no source, and a later compile or check may correct it. A new note you make there is reported by lint, and an agent offers to file it as a capture. If an agent rewrites a page while you have it open with unsaved typing, Obsidian asks which to keep.

#### Commands inside Obsidian

`wiki obsidian --plugin` puts llm-wiki's plugin in the vault that holds your wikis, and in no other. Open the vault in Obsidian. If it asks whether you trust the author of the vault, choose "Trust author and enable plugins": the plugin it means is this one. If it doesn't ask, open Settings, then Community plugins, turn community plugins on, and check llm-wiki is switched on. Then open the command palette and type `llm-wiki`:

- **Save this note to a wiki.** The note in view becomes a waiting note of the wiki it is in, or of one you pick. An agent's next compile works it into the pages.
- **Take in the inbox now**, **Find across every wiki**, and **What needs attention**, which shows what `wiki status` prints.
- **Compile this wiki's waiting notes** and **Sync: save and share this wiki**, for the wiki of the page in view.

The status bar shows how many notes wait. When you open a page of a wiki that an agent is compiling, a notice says so, so you don't type into a page that is about to be rewritten.

The plugin runs the `wiki` command on this computer, so it works on a computer and not on a phone. It runs only when you choose a command, apart from the count for the status bar, and only on the vault it is in. Where the command is, is written in `~/.config/llm-wiki/obsidian-command`, on this computer and never in the vault, so nothing a sync brings can change what runs. The plugin is a copy: after an update of llm-wiki, run `wiki obsidian --plugin` again and restart Obsidian.

### Typing a note yourself: the inbox

You don't need a session to add something. Put a markdown note in a folder called `inbox` and the next session takes it into the wiki's notes, where it waits to be compiled like any other:

- `inbox` inside a wiki, such as `~/wikis/my-project/inbox`, is for that wiki.
- `inbox` at the top of the collection is for the shared wiki. `wiki obsidian` makes it.

It works from Obsidian, a phone that syncs the vault, or any editor. The note is taken once it has been unchanged on that machine for two minutes, so one you are still typing, or one still arriving from a sync, is never cut in half. It is removed from the inbox only after it is saved. It is left where it is when it is empty, over 200 kB, not a `.md` file, or a link. Pictures and other files in an inbox stay there.

`wiki inbox` takes what is ready now, and says what it took and why it left the rest. `wiki inbox --now` doesn't wait the two minutes, for when you have finished typing.

### Wikis without git

Git is not needed. If an app such as Obsidian Sync or iCloud already carries your wikis folder to your other devices, run `wiki history on "Obsidian Sync"`, naming the app. `wiki setup git` asks the same thing where the folder is already an Obsidian vault.

- What you would lose without git is every earlier version of a page. `wiki history on` keeps them on this machine instead: a snapshot at session start, after a compile, and at each `wiki sync`. They live outside the folder, in `~/.local/state/llm-wiki/history`, so the app never carries them and nothing shows in the vault. Nothing is sent anywhere.
- `wiki history` lists the snapshots. `wiki history <snapshot>` lists what changed in one, and `wiki history show <snapshot> <file>` prints a file as it was. To put a page back, ask an agent to restore it from a snapshot. `wiki history off` stops keeping them, and leaves what was kept.
- Run it once on each computer: each keeps its own history. Hidden files are never kept, so Obsidian's settings stay out.
- Use one app to carry the folder, never two. Computers can't see each other's compile in progress, so let one session finish before another starts elsewhere. Without git, nothing checks a note for a password before the app carries it.

```
$ wiki history
HISTORY  1 snapshot of ~/wikis - on this machine only
      ab958b9 - 2026-12-01 09:21 - history turned on
      What changed in one: wiki history <snapshot>. A file as it was: wiki history show <snapshot> <file>
```

Don't use the Obsidian Git plugin on the collection. It commits on a timer and can pull with a rebase. `wiki sync` already does the committing and pushing.

### Several sessions at once

Safe. Saving a note adds one new file and touches nothing else, so any number of sessions can save at once. Compiling changes shared files, so a lock keeps it to one session per wiki. A session that finds the lock held skips compiling and carries on, and a later pause picks the notes up.

A lock frees itself 30 minutes after its holder last renewed it, so a session that was closed mid-compile doesn't block the wiki for long. `wiki lock <wiki> --who` says who holds it, and `wiki unlock <wiki>` frees it now.

### Tips

Some features only help once you know they exist. When something in your own wikis suggests one would help, Claude mentions it, at most once a session and only at a stopping point. For example: a repository you're working in has docs but no wiki, a skill of yours lives only on this machine, or the journal has entries but you've never asked for a standup.

- A tip rests for two weeks after it's shown.
- Say "don't suggest that again", and Claude mutes it for good. `wiki tips --mute <name>` does the same, and `--unmute` brings it back.
- Once you've used the feature, its tip stops.
- `wiki tips` lists every tip that applies right now, with its evidence. `wiki status` says when there are any.

Tips come from the plugin's session hook, so other agents don't show them on their own. Run `wiki tips` now and then instead.

## Engineering workflows

This part is for people who work across code repositories: how a session finds the right wiki, how a project's habits reach every agent, and how repeated corrections become rules. The command most people need here is `wiki which`, which prints the wiki that covers the repository you're in.

```
$ cd ~/dev/billing-api
$ wiki which
~/wikis/billing-api
```

### Many repositories

The goal: a session working in repository A that needs a client from repository D finds what any earlier session learned about that client.

- **One wiki per project, found by repository name.** The wiki for a repository is named after it, the last part of its remote URL, so the wiki for a dependency is found by name, with no search and no configuration.
- **Knowledge lives with its owner.** What a session learns about D's client goes in D's wiki, even when the session is working in A. A's wiki keeps only what's specific to how A uses it, and cites D's page.
- **Look before reading source.** When work touches another repository, the agent reads that repository's wiki index before answering from its code.
- **Wikis appear on demand.** The first session with something to file about a repository creates its wiki.
- **Unknown owner.** The agent searches the indexes by keyword. `wiki find <word>` does the same for you.
- **Shared knowledge.** Anything that holds beyond one project goes in the shared wiki: how you want agents to work, how shared libraries, internal tools and vendors behave, pipelines and environments, team practice, guild decisions. Before saving anything, the agent asks whether another repository would need it. Every session reads the shared wiki's index at its start, so what's there gets used.
- **Working agreements.** The shared wiki's `wiki/conventions.md` has a `For agents` section: how you want agents to work with you in every repository, such as when to commit, how to write, and when to ask. Every session reads it at its start. Corrections you repeat land there.
- **Who uses what.** `wiki deps` maps which repository owns which package, and which of your repositories use each other's, from `go.mod`, `package.json` and `pyproject.toml`. `--write` saves it to the shared wiki's `data/dependencies.csv`.
- **The wiki, not the agent's memory.** Some agents keep notes of their own, per project folder, which no other repository sees. The handbook tells them to save to the wiki instead, and [`wiki harvest`](#bring-in-claude-codes-own-memory) brings in what they saved before.

To keep work and personal knowledge apart, see [Work and personal collections](#work-and-personal-collections).

#### A repository whose folder name differs from its wiki

Sessions find a wiki by the repository's name. When a repository belongs to a project wiki under another name, say a `history` repo whose work lives in the `cloud-dvr` wiki, tell the tools once:

```
wiki cover cloud-dvr history
```

When no wiki covers a repository, `wiki which` suggests wikis with a similar name and prints this command.

#### One project, several repositories

Some repositories are really one product: one piece of work touches several, and the same facts matter to all of them. Give those one wiki:

```
wiki new my-product
wiki cover my-product repo-one repo-two repo-three
```

A session in any of them then uses `my-product`. The test: if one session routinely works across the repositories, they are one wiki. If each is worked on alone and they only call each other, keep them separate.

To take a repository back off, `wiki uncover <repo>`. `--new` also gives it a wiki of its own. Its pages stay where they are until you say to move them.

### Starting a session in a folder of clones

A session usually belongs to one repository, and its wiki is the one that covers it. Some people work differently: a folder for a ticket, which is not a repository itself, holding clones of the repositories the ticket touches.

```
~/repos/INFRA-17937/
  CONTEXT.md
  srebot/              a clone
  srebot_deployment/   a clone
```

Start a session in that folder and it uses the wikis of the clones inside. It says so at the start, naming them, so you can say if that is wrong. A clone with no wiki yet is named too. Started inside one of the clones, a session uses that repository's wiki, as anywhere else.

Up to three wikis are read in full, and any more are named for the agent to open when the work reaches them. Only the folders directly inside are looked at.

In a folder that is no repository and holds none, the session uses the shared wiki, says so, and the agent asks whether you want llm-wiki used for that work.

Where the folder, or the branch, is named for a Jira ticket, a note saved there ends with a `Ticket: INFRA-17937` line. With the [Jira extension](extensions.md) set up, the session is told at the start which ticket it is on, and `wiki jira check` can close an open item through that line when the ticket is done.

#### It asks once, and remembers

The first time a session starts in a folder like that, the agent asks: do folders like this one always work this way? Say yes and it records a pattern, after showing it to you. The next session in a folder of that kind uses the pattern, tells you which one it recognised, and asks nothing. If it is wrong, say so and the agent changes it.

Patterns are lines in `workflows.md` in your shared wiki, so your other machines have them too:

```
- in `~/repos/*-[0-9]*`: the wikis of the repositories inside.
- in `~/notes`: `global`.
- in `~/scratch/*`: no wiki.
```

A pattern is a full path that may hold `*`, `?` and `[...]`. A `*` stops at a slash, so `~/repos/*` covers the folders directly inside `~/repos` and nothing deeper. The first line that fits wins. A pattern can say three things:

| It says | A session in a matching folder uses |
|---|---|
| `inside` | the wikis of the repositories cloned directly inside it |
| a wiki's name | that wiki |
| `none` | no wiki. llm-wiki stays out of that session |

You can manage them yourself:

```
wiki workflows                                  # list them
wiki workflows add '~/repos/*-[0-9]*' inside    # add one, or change it
wiki workflows remove '~/scratch/*'
wiki workflows check ~/repos/INFRA-17937        # what a session there would be told
```

Patterns only apply outside a git repository. Inside one, the repository's wiki is the session's.

### Work and personal collections

One collection, `~/wikis`, is enough for most people. To keep work wikis apart from personal ones, each with its own git remote and its own shared wiki, add a second collection:

```
wiki setup collections
```

It asks for a name, a folder (`~/wikis-work`, say), and rules that pick which repositories go there. A rule starting with `~` or `/` matches a repository's folder, such as `~/dev/work/*`. Any other rule matches its remote URL, such as `*gitlab.com:acme/*`. The list lives in `~/.config/llm-wiki/collections`, one line per collection: the name, the folder and the rules, separated by tabs, with the rules separated by commas. The first collection with a rule that matches wins.

```
work	~/wikis-work	*gitlab.com:acme/*,~/dev/work/*
```

From then on, `wiki` commands, `wiki start`, the Claude Code hook, the Antigravity, Codex and Cursor setups, and the MCP server for the Chat tab use the collection for the repository you're in. The Obsidian plugin uses the vault it is in. Anything that matches no rule stays in `~/wikis`. `wiki collections` lists them, `--collection NAME` picks one by name for any command, and `wiki status` mentions notes waiting in the others.

```
$ wiki collections
default    ~/wikis  <- here
Only the default. wiki setup collections adds another, such as one for work.
```

Setting `WIKIS_DIR` overrides all of it, for one command or one shell. Use it for a one-off, not as a second collection.

Setup doesn't move existing wikis. To move one, move its folder into the other collection and commit in both.

### Start a wiki from a repository's docs

A new wiki is empty, so for its first few days it can't answer much. Most repositories already explain themselves, so start the wiki from that:

```
wiki seed ~/dev/billing-api
```

It copies the repository's README, its agent instructions (`CLAUDE.md`, `AGENTS.md`, Cursor and Copilot rules), its Claude skills, top-level guides like `ARCHITECTURE.md` and `CONTRIBUTING.md`, its `docs/` folder, and decision records into the wiki's `raw/`, with a note saying where they came from. It takes only files git tracks, skips changelogs, licenses and dependencies, leaves out anything over 100 kB, and stops at 20 documents. The next session in that repository answers what you asked first, then compiles them at the first pause, as one batch: it reads them together and writes each page once. Say "compile" to have it done now.

Run it without a path inside the repository. `--dry-run` shows what it would copy, `--max N` changes the limit, `--wiki NAME` puts the copies in another wiki, and running it again copies only what's new.

With the plugin, a session in a repository that has no wiki offers to do this.

The copies are the repository's docs as written, which can be out of date. The agent treats their claims about code as unchecked until it checks them against the code.

### Bring in Claude Code's own memory

Claude Code keeps notes of its own: corrections, working rules, project facts. It saves them per project folder, so a rule saved while working in one repository never reaches another, or a teammate. `wiki harvest` copies them into the wikis:

```
wiki harvest --dry-run    # where each note would go
wiki harvest
```

Corrections go to the shared wiki, headed for its `For agents` conventions. Project facts go to the wiki of the project they were saved in. Notes from a folder with no known project go to the shared wiki, and the next compile files them where they belong. Notes about you stay behind unless you add `--with-user`, which sends them to the shared wiki too. Each wiki gets a note saying where every copy came from. Your Claude Code memory is never edited or deleted, and running it again copies only what's new or changed. A tip mentions it when there's memory to bring in.

### Project procedures and tools

Each project can say how work there gets done and what it needs, in its wiki's `wiki/conventions.md`:

```
## For agents

- Run pnpm check before calling a change done.
- After a push, check CI with gh pr checks and fix what fails.

## Tools

- gh (cli): PR status and CI after a push.
- supabase (mcp): the production database. Read-only unless asked.
```

`wiki start` prints both at every session start, after the shared wiki's, so every agent follows the same definition of done, not just the one whose app happens to remind it. It marks each `cli` tool installed or not. It can't see an agent's MCP servers, so the agent checks those, and tells you when the work needs one it doesn't have, instead of skipping the step. Sessions add lines as they learn them. To begin, tell a session in the project "record this project's procedures and tools".

`wiki setup tools` lists the command-line tools your wikis name, and whether each is installed here. It adds no permission for them, because a name on a wiki page could otherwise let agents run anything that program can do. To let Claude Code run one command without asking, add a rule for that command alone to `permissions.allow` in `~/.claude/settings.json`, such as `Bash(git status *)`. `wiki permissions` prints the rules setup itself offers, for the wiki commands that write.

### Reminders

A rule your agent read at session start can be out of mind by the time it applies. For a rule that keeps getting missed, say when it applies, under `## Reminders` in a wiki's `wiki/conventions.md`:

```
## Reminders

- before bash `git push`: Check that the pre-commit hooks ran, and check CI after.
- on edit `payments/*`: Money is in cents, never floats.
- before tool `Agent`: Set the model explicitly, and say why in a line.
```

- `before` stops the first matching call once and shows the rule, so the agent reads it before acting. The same call made again goes through.
- `on` hands the rule over with the call's result, for things worth knowing but not worth a stop.
- `bash` matches text a command contains, `edit` a file being edited, by its path under the project folder, and `tool` a tool's name. `*` matches anything.

The shared wiki's reminders apply in every project. One reminder is built in: on a command that looks like a release or a deploy, such as `gh release create` or `terraform apply`, the agent is told to record the job, so that a job done three times can become a script. Each is given once a session, and again after a compaction.

They run through the Claude Code plugin and, with Antigravity installed, its plugin: Gemini gets `before` as a stop on the call, and `on` just before its next step, once a conversation (Antigravity has no compaction event). Other agents don't get them, so keep the rule in `For agents` too, where every agent reads it. `wiki lint` tells you about a line it couldn't read.

### Stop repeating yourself

When you correct the agent, paste review comments on code it wrote, or watch it do the same steps again, it notes that. Once the same thing has come up a few times, it asks one question with the evidence and offers a fix:

- **The same review comment keeps coming back.** It becomes a line on the project's conventions page, and agents check code against it before calling the work done.
- **You keep correcting how a shared library is used.** The rule goes in that library's wiki, so every repository that calls the library gets it.
- **The same procedure in different repositories** becomes a [team skill](#team-skills).
- **The same mechanical steps over and over** become a small script.

A pattern is ready after 3 sightings, or 2 when they are review comments or come from different repositories. A "no" is remembered. `wiki patterns` shows what every wiki is tracking. A mistake an agent catches itself, with no one correcting it, counts like a correction.

Paste merge request comments into the session that wrote the code. They are the best evidence there is.

### Team skills

A skill that comes out of a repeated procedure lives in the wiki that owns it, as `skills/<name>/SKILL.md`: the shared wiki for skills that apply everywhere, a project's wiki for that project's. Everyone who syncs the collection gets it, and a fix reaches everyone. The skill holds the steps and points at wiki pages for the facts, so a corrected page corrects the skill. Each wiki's index lists its skills, so agents without skills can follow them as how-tos.

Claude Code looks for skills in `~/.claude/skills`. `wiki skills link` links every team skill there. The plugin does it at every session start, and `upgrade` and `setup` do it too, so new ones show up without you doing anything. `wiki skills` lists them. A skill of yours with the same name is left alone and shown as a clash.

To share a skill you already have, move its folder from `~/.claude/skills` into `~/wikis/global/skills/`, or a project wiki's `skills/`, then run `wiki skills link`. It's linked back where it was, and everyone else gets it on their next pull.

### What a message finds

An agent that isn't handed a page mostly doesn't go looking for one. So when you send a message, the plugin's hook searches every wiki for its words and hands the agent the pages and notes that fit, up to four lines, beside your message.

- A ticket key such as `VID-74441`, or a name out of code such as `fetch_order_total`, is enough on its own, in an index line, a page's text or a note not compiled yet. It is found in any wiki, with the session's own first.
- Ordinary words of five letters or more need two, in one index line or one note, and count only in the wikis the session is using: its project's, or those of the clones in its folder, and the shared one.
- Nothing is handed over when nothing fits, in a folder a pattern sets to no wiki, or in a background compile.
- A page or note is named once a session, and the text says earlier sessions wrote it and it can be out of date.

It works in Claude Code, Codex and Antigravity, and needs `python3`. `wiki stats` counts how often it handed something over.

### Hand work to cheaper models

A session on your most capable model doesn't need to spend it on a test run or a sweep across 200 files. Sessions hand that kind of work to sub-agents on cheaper models, check what comes back, and keep design, debugging and review for themselves. This needs an agent that can run sub-agents on a chosen model, such as Claude Code.

Your preferences live in `~/wikis/delegation.md`:

- **mode:** `off` never hands off unless you ask. `ask`, the default, suggests each handoff and waits for a yes. `auto` hands off and tells you after.
- **Who does what:** kinds of work, each with a model and effort. A kind listed here goes to that model by default, whatever its size. Rows marked `stay` never leave the session. Edit it to match the models you use.
- **Auto:** kinds of work you've approved without asking. After you say yes to the same kind three times, the session offers to add it.

`wiki setup delegation`, or `wiki delegation off|ask|auto`, sets the mode. `wiki delegation` shows how often each kind of handoff came back fine, needed fixing, or was redone. With the plugin, the start of each subagent or sub-session is logged for you, and shows under OPEN until the agent records how it went. One still without an outcome after a day is counted as unrecorded instead.

### Living with your other tools

- **Markdown lint hooks.** If a hook checks every markdown file Claude writes, exclude `~/wikis/*/raw/*`. Notes in `raw/` are kept as captured and never edited, so a hook that flags one pushes the agent to break that rule. Pages under `wiki/` can stay linted.
- **"Only commit when I ask."** The handbook commits and pushes the wikis on its own, so add an exception for `~/wikis` to that rule, in your `CLAUDE.md` or the shared wiki's `For agents` conventions.
- **Commit-message conventions.** Wiki commits start with the wiki's name, such as `billing: ingest 3 notes`. If a skill or hook wants a ticket number first, tell it to skip `~/wikis`.
- **Reply style.** Reports and standups follow your own reply style when you have one, such as no headers or short replies.

## Journal and reports

This part covers what you did and what the wikis are worth: standups from your real work, a weekly report, and notes about llm-wiki itself. Most people just ask "give me my standup". The command behind it is `wiki standup`.

### Work journal and standups

Ask "what did I do yesterday?" or "give me my standup", and the agent answers from what you actually did:

- **Your commits** in every repository under your code folders, matched to each repository's `user.email`.
- **Journal entries.** One line the agent writes at a stopping point for work that leaves no commit: an investigation, a review, a dead end, a deploy.
- **Wiki notes and changes** in the range.
- **Work in progress:** uncommitted files, unpushed commits, open branches. These become "Today".
- **Open `Check` and `Conflict` lines** in the wikis. These become "Blockers".

`wiki standup` gathers that material. The agent writes it up as a standup, a summary by project, or a detailed report.

```
wiki standup                      # last workday through now
wiki standup --since week --format summary --exclude 'personal-*'
wiki standup --day 2026-10-21 --only 'billing-*'
```

`wiki open` lists what agents recorded as waiting on someone or due on a date, in every wiki, past-due first.

![wiki open listing two open items in one wiki, one of them overdue, then wiki stale naming a page not verified in over 90 days](assets/open-stale.gif)

The journal is personal. It sits beside the wikis, not in one, and isn't committed unless you set `commit` to `yes`. Add a line yourself with `wiki journal note <project> "what you did"`.

#### Fill in past days

The journal starts empty, but Claude Code keeps a transcript of every session, and Antigravity keeps one of every Gemini conversation.

```
wiki journal backfill --since 14d
```

This writes a short digest, `~/wikis/journal/backfill.md`, per day and project, from both: what you asked for, which files changed, how it ended. It needs `python3`. Then tell an agent "backfill my journal". It writes entries from the digest and deletes it.

#### Journal settings

Settings live in `~/wikis/journal/config`. Walk through them with `wiki setup journal`, change one with `wiki journal set <key> <value>`, and see them with `wiki journal`.

| Setting | Default | What it does |
|---|---|---|
| `enabled` | `yes` | Turns the whole feature on or off. Also `wiki journal on` and `off`. |
| `commit` | `no` | `yes` commits and pushes journal files with the wikis. `no` keeps them on this machine. |
| `entries` | `yes` | `no` stops the agent writing journal lines. Reports still use commits and wiki notes. |
| `format` | `standup` | Default report shape: `standup`, `summary`, or `detailed`. |
| `since` | `lastworkday` | Default range: `lastworkday`, `yesterday`, `today`, `week`, `lastweek`, a number of days like `7d`, or a date. |
| `day_starts` | `04:00` | Work before this local time counts toward the previous day. |
| `workdays` | `12345` | Days that count as workdays, 1 for Monday. A Monday standup then covers Friday. |
| `code_dirs` | `~/dev` | Folders to search for repositories, separated by colons. |
| `depth` | `4` | How deep to search them. `wiki journal depth` says what depth reaches all of yours. |
| `authors` | empty | Extra commit emails or names that are you, separated by commas. |
| `exclude` | empty | Repositories and wikis to leave out, as comma-separated globs, such as `personal-*`. |
| `save` | `no` | `yes` saves each report as `journal/YYYY-MM-DD-<format>.md`. |
| `keep_days` | `0` | Deletes journal days older than this. `0` keeps everything. `wiki journal prune` does it now. |
| `max_commits` | `15` | Commits listed per repository in a report, newest first. `0` lists them all. Detailed reports always list them all. |

### Is it paying off?

The weekly report (`wiki report`) counts how many sessions opened each wiki's pages, from the transcripts on this machine. It also lists searches that found nothing, which `wiki find` logs itself. Those words are the pages you're missing. Compiling a wiki counts as opening it too, so a busy wiki's count runs a little high.

With the plugin, a session that opens a page of a wiki logs a lookup for it, once per wiki per session, so nobody has to remember to. `wiki stats` counts those and the searches. Only reads are logged, so every lookup counts as a hit: what a wiki gives you is how many sessions use it and which searches come back empty. Older handbooks asked agents to log misses by hand, and `wiki stats` still counts those. Everything stays on your machine.

```
wiki stats           # the last 30 days
wiki stats week
```

A wiki nobody opens may not be worth keeping.

### Weekly report

Once a week, Claude offers a short report on the wikis, at a stopping point. Ask for it any time with "give me my wiki report", or run `wiki report` to see the raw material.

- **Tokens:** what Claude Code spent per project over the week, from its own session records, and roughly how much of that went into the wikis. That share is an estimate, from the size of what sessions sent to the wikis and got back, split into lookups (reads, searches, session starts) and upkeep (captures, compiles, lints, syncs, status). With Antigravity installed, Gemini's conversations get a table of their own, by the project their file paths point at, with the same two shares. It isn't added to Claude's, since the two count tokens differently.
- **What the wikis gained:** notes captured, notes compiled, pages created and updated, skills added.
- **Wiki use:** how many sessions opened each wiki's pages, and which searches found nothing.
- **Needs you:** what's waiting on a person. Open contradictions, proposed fixes nobody has answered, a pile of notes waiting to be compiled, pages unchecked for 90 days, and tips you muted. The report leads with this when there's anything in it.

`wiki report --since lastweek`, or any range `standup` takes, changes the period. A week with a report offer gets no tip, so there's only one nudge.

<!-- visual: terminal output: wiki report over a week in a sandbox collection -->

### Help improve llm-wiki

Agents notice where llm-wiki gets in their way: a command that failed or misled them, two handbook instructions that conflicted, a step they had to work out by reading `wiki.sh`. With feedback on, they keep a note of it, so it gets fixed instead of forgotten. It's off until you choose:

```
wiki setup feedback
```

- **off:** nothing is kept.
- **notes:** agents keep notes on this machine for you to read.
- **share:** the same, and you can file one as an issue on llm-wiki's GitHub. You read each one first, and nothing is sent without your yes.

Agents keep at most one note a session, at a stopping point, never in the middle of your task, and say so in a line. Notes stay outside your wiki collection, so they never reach teammates.

| Command | Does |
|---|---|
| `wiki feedback` | Lists the notes: kind, how often seen, summary, id |
| `wiki feedback show <id>` | The issue it would file |
| `wiki feedback send <id>` | Shows it, and files it if you say yes: with `gh` when it's signed in, or a filled-in form in your browser |
| `wiki feedback dismiss <id>` | Drops one |

Before a draft is shown, it's scrubbed: home paths, emails, git remotes, and the names of your projects, wikis and accounts are replaced. If `gitleaks` is installed, it checks for secrets too. Scrubbing catches what it knows about, not everything, so read the draft before you say yes. `wiki status` lists notes waiting under To do, and the weekly report lists them under Needs you, with how to read and file them. With `share`, an agent also reminds you, at most once a day: not for notes from today, and not for three days after you last ran `wiki feedback`.

## Settings

This part is for changing how llm-wiki is set up on this machine. `wiki setup` walks through every setting. Rerun it any time: it shows what you have and changes only what you change.

You can also do it in your session. Ask your agent to walk you through setup (in Claude Code, `/llm-wiki:setup`) and it goes through each setting with you, the unanswered ones first, using `wiki setup --guide`. A token stays yours to store. So is anything that makes llm-wiki work with nobody watching: turning on [background compile](#background-compile), turning on an [extension](extensions.md#what-an-agent-may-do-and-what-only-you-may) that runs by itself, a shorter time between an extension's runs, and the [schedule](extensions.md#running-on-a-schedule). `wiki setup`'s own questions are refused in an agent's shell, even one that looks like a terminal, because some answers turn those on. The agent tells you what to run yourself.

- `wiki setup --list` prints every setting and marks the ones still at their default.
- `wiki setup --new` asks only about what's new since you last ran it.
- `wiki setup --pending` lists the topics setup has no answer on, without asking anything. `wiki setup keep <topic>` leaves one as it is and stops setup asking about it.
- `wiki setup --guide journal`, or any other section, gives your agent just that section.
- `wiki setup <section>` reruns one section: `collection`, `collections`, `tools`, `git`, `workflows`, `claude`, `plugin`, `permissions`, `antigravity`, `codex`, `cursor`, `microsoft-copilot`, `upgrade`, `skills`, `completion`, `delegation`, `feedback`, `palette`, `theme`, `helper`, `chat`, `obsidian`, `extensions` or `journal`.
- `wiki setup format`, or any journal setting's name, edits that one setting. `wiki setup git.identity` sets the name and email wiki commits use.
- `wiki setup palette`, `theme` and `feedback` take a value too, such as `wiki setup theme dark`, so an agent can set them without questions.
- `wiki setup --fresh` undoes what setup did on this machine, keeping your wikis, then walks through setup as if for the first time. `wiki uninstall` only undoes it. `--dry-run` says what it would do.

`wiki update` brings llm-wiki itself up to date, then pulls, upgrades and pushes every collection, asks about new settings, and prints what's new. `wiki news` prints what's new on its own.

### Tab completion

Press Tab after `wiki` to fill in commands, wiki names, journal settings and their values, tip names, and folders for `wiki seed`. `wiki setup` offers to turn it on for zsh or bash: it adds one line that loads a small file in `~/.config/llm-wiki/`. The line goes in `~/.zshrc` for zsh. For bash it goes in `~/.bash_profile` on a Mac and `~/.bashrc` on Linux, or in whichever of the two already has the `PATH` line `wiki link` added. Setup rewrites that file each time, and the candidates come from `wiki` itself, so updates never leave completion stale. Rerun the step alone with `wiki setup completion`.

### Background compile

An experiment, off by default: a headless agent compiles a wiki's waiting notes, so your session doesn't start with them. It runs with nobody watching, so you turn it on yourself, at a terminal.

- `wiki compile <wiki>` compiles that wiki's notes now and waits. `--background` doesn't wait.
- `wiki compile on` makes session start do it in the background. A session can't run it: from an agent's shell it is refused, with the command to type. `off` stops it, and a session may run that.
- `wiki compile` alone shows the setting and the last runs.
- `wiki compile <wiki> --clear`, at a terminal, lets a held wiki sync and compile again once you have looked at what its run changed.

The agent is `claude` unless `~/.config/llm-wiki/compile` names another, with an `agent=` line for a command that reads the prompt on stdin, and `model=` for the model `claude` runs, `sonnet` by default.

The notes it compiles can come from other people, so the agent is kept to what a compile needs. It reads your wikis' folder, and edits only its own wiki's pages and `data/`, its `index.md`, `log.md`, `open.md` and `patterns.md`. New notes, for this wiki or another, go in with `wiki capture`. It never writes `wiki/conventions.md`, whose lines every later session is handed: a note that asks for a change there waits for a session with you. It runs only the wiki commands a compile needs, on that wiki. Claude Code reads none of your settings files for it and starts no MCP server. It gets a short list of variables and no tokens beyond its own sign-in: name any other it needs in `~/.config/llm-wiki/compile` as `env=NAME`. A sign-in through an `apiKeyHelper` in your `settings.json` doesn't reach it. It can't check a page against a repository's code.

A run takes the compile lock, gets 20 minutes, and never resolves a contradiction. When it ends, what it changed in its wiki is checked, along with what git runs or reads in that wiki's repository. If it touched anything a compile never writes, such as a note in `raw/`, `AGENTS.md`, `rules/`, `wiki/conventions.md`, git's settings or hooks, a link or a program, it is held: nothing is synced, its changes stay for you to look at, `wiki status` says so, and that wiki doesn't sync or compile until you run `wiki compile <wiki> --clear` at a terminal. Otherwise it syncs. A run that fails or runs out of time syncs nothing. With git or `wiki history on`, what it changed in the wiki is put back, with a copy kept beside its log, so its notes wait for the next run, unless the wiki had uncommitted changes when it began. With neither, its changes stay. `wiki status` says which.

### The compiled helper

Some commands have a faster version written in Go: `find`, `which`, the table of `status`, `capture`, `feedback add`, the MCP server, the token tables of `report`, the body of `standup`, and `journal backfill`'s digest. Nothing needs it. Without it they run the Bash and Python they always have, only slower.

`wiki update` and `wiki helper fetch` download the helper released for your version of llm-wiki, and keep it only if its SHA-256 matches the one your version names. Session start fetches it too, in the background, when it's missing. `wiki helper auto off` stops that, and `wiki setup` asks about it once. Downloads go under `~/.local/share/llm-wiki/helper/`.

```
$ wiki helper
helper: off, because LLM_WIKI_NO_GO is set
This checkout names release 5610c80c429b, protocol 28, for darwin-arm64.
Fetched automatically at session start: on
```

`wiki helper` says which helper is in use and why. `LLM_WIKI_NO_GO=1` turns it off for a command.

## All commands

Run `wiki --help` for the full list with every option. Commands marked "mostly for agents" are ones the handbook has agents run. You can run them too.

### Everyday

| Command | What it does |
|---|---|
| `wiki status` | Every wiki: handbook version, notes waiting, lock. A TO DO list ends it, each item with its fix: `Run:` a command, `Ask an agent:` a request, or `Do:` a step. |
| `wiki find <words>` | Search every wiki's index, then page text, then the notes not compiled yet. |
| `wiki open` | What agents recorded as waiting on someone or due on a date, in every wiki, past-due first. `--data` prints it for a program. |
| `wiki pending [<wiki>]` | Notes waiting to be compiled. `--show` prints a wiki's in one go. |
| `wiki stale [days]` | Pages not verified in that many days, 90 by default, or 50 commits behind their repository. |
| `wiki inbox [--now]` | Take the notes you typed into an `inbox` folder into the wikis now, and say why any was left. |
| `wiki history [on\|off\|<snapshot>\|show <snapshot> <file>]` | For wikis with no git: keep every earlier version on this machine, list the snapshots, and print a file as it was. |
| `wiki obsidian [--no-open\|--plugin]` | Open the wikis in Obsidian as one vault, with starter settings. `--plugin` adds llm-wiki's commands inside Obsidian. [llm-wiki in Obsidian](obsidian.md) has the steps. |
| `wiki tour [--clean] [--dir DIR]` | A hands-on tour for your agent, on a made-up project in a sandbox. |
| `wiki news [--all]` | What's new in llm-wiki since you last looked. `wiki update` prints it too, and `wiki status` says when there's something new. |
| `wiki tips [--mute NAME]` | Features your own wikis suggest you'd get something out of. `--unmute` brings one back. |

### Wikis and repositories

| Command | What it does |
|---|---|
| `wiki which [repo]` | The wiki that covers a repository, by default the one you're in. |
| `wiki list [--names]` | The wikis here, and the repositories each covers. |
| `wiki pages <wiki> [--data]` | A wiki's pages and their titles. |
| `wiki collections` | The wiki collections on this machine and the repositories each one takes. `--collection NAME` picks one for any command. |
| `wiki new <name\|path>` | Create a wiki from the template. Usually the agent does this. |
| `wiki cover <wiki> <repo>...` | One wiki for several repositories. |
| `wiki uncover <repo>... [--new]` | Take a repository off the wiki that covers it. `--new` also gives it a wiki of its own. |
| `wiki seed [<repo>]` | Start a wiki from a repository's own docs. `--wiki NAME`, `--max N`, `--dry-run`. |
| `wiki harvest [--dry-run] [--with-user]` | Copy Claude Code's own memory notes into the wikis. |
| `wiki deps [--all] [--write]` | Which repository owns which package, and which use each other's, from `go.mod`, `package.json` and `pyproject.toml`. `--write` saves it to the shared wiki's `data/dependencies.csv`. |
| `wiki workflows [add\|remove\|check\|skip]` | Where sessions outside a repository belong. |
| `wiki patterns` | Recurring feedback, and which patterns are ready. `patterns seen` tallies a sighting, mostly for agents. |
| `wiki skills [link]` | List team skills, or link them for Claude Code. |

### Upkeep, mostly for agents

| Command | What it does |
|---|---|
| `wiki start [<repo>]` | Session start in one call: the wiki for this folder, a pull, the indexes, `For agents`, and what waits. |
| `wiki capture <wiki> <slug>` | Save a note piped in, named from the clock. `--file NOTE` reads it from a file, `--copy FILE` stores a document unchanged. |
| `wiki lock <wiki>` | Take the compile lock. `--release [<token>]`, `--renew [<token>]`, `--who`, `--as <name>`. A renew works from the folder that took the lock, or with its token. |
| `wiki unlock <wiki>` | Free a stuck compile lock. |
| `wiki log <wiki> <type> [title]` | Append a `log.md` entry and print its counts. `wiki log --help` has the options. |
| `wiki index <wiki> [--check]` | Bring `index.md` in step with the pages' titles and summaries, keeping its order and headings. |
| `wiki lint <wiki>...`, `--all` | The mechanical health checks: broken links and citations, index gaps, frontmatter, size, stale pages, waiting notes. Changes nothing. |
| `wiki sync <wiki> [-m MSG]` | Commit this wiki's changes, pull with a merge, and push. |
| `wiki compile [<wiki>] [--background \| --clear]`, `on`, `off` | Compile with a headless agent. `on` is yours, at a terminal. `--clear` lets a held wiki sync again. See [Background compile](#background-compile). |
| `wiki upgrade <name>`, `--all` | Bring a wiki's handbook, or every wiki's, up to the template's. Edited files are kept beside the new ones. |

### Journal and reports

| Command | What it does |
|---|---|
| `wiki standup [options]` | Raw material for a standup: `--since`, `--until`, `--day`, `--format`, `--only`, `--exclude`, `--max`, `--save`. |
| `wiki journal` | The journal's settings and today's entry count. Also `on`, `off`, `set <key> <value>`, `depth`, `keep`, `note`, `backfill`, `path` and `prune`. |
| `wiki report [--since R]` | The weekly report: tokens, what the wikis gained, lookups, and what needs you. |
| `wiki stats [range]` | Lookups sessions logged by opening a wiki's pages, and searches that found nothing. 30 days by default. |
| `wiki delegation [off\|ask\|auto]` | Handoff mode, and how handoffs went by kind of work. `delegation log` records one, for agents. |
| `wiki feedback [show\|send\|dismiss <id>]` | Notes agents kept about llm-wiki itself, and filing one as an issue after you read it. |

### Setup and this machine

| Command | What it does |
|---|---|
| `wiki setup` | Walk through every setting. `--new`, `--list`, `--pending`, `--guide`, `--fresh`, `keep <topic>`, or one section. See [Settings](#settings). |
| `wiki update [--wikis-only]` | Update llm-wiki, then pull, upgrade and push every collection, and say what's left. `--wikis-only` skips updating llm-wiki. |
| `wiki uninstall [--dry-run]` | Undo what setup did on this machine. Your wikis and settings are kept. |
| `wiki init [--git]` | Create the collection at `~/wikis` and its shared wiki, `global`. `wiki setup` does this for you. |
| `wiki claude [--print]` | Add the wiki line to `~/.claude/CLAUDE.md`, so every session finds its wiki. `--print` prints it for another agent's instruction file. |
| `wiki link [--yes]` | With the plugin: make `wiki` a command in every terminal. |
| `wiki permissions` | Print the Claude Code allow rules for the wiki commands that write, and Antigravity's grants when it's installed. |
| `wiki mcp [--print]` | A local MCP server over your wikis, for sessions with no file access, such as the desktop app's Chat tab. `wiki setup chat` adds it there. |
| `wiki setup microsoft-copilot` | A Microsoft 365 Copilot agent that reads a wiki repository on GitHub. [Set up with another agent](other-agents.md) has what it needs. |
| `wiki helper [fetch \| auto on\|off]` | Which compiled helper is in use, and download the one released for this version. See [The compiled helper](#the-compiled-helper). |
| `wiki extensions` | Commands of your own, and optional ones that ship with llm-wiki, such as `wiki jira` and `wiki confluence`. `wiki extensions add <name>` turns one on, which you do at a terminal for one that runs by itself. [Extensions](extensions.md) has the rest. |
| `wiki completion zsh\|bash` | Tab completion for your shell. `wiki setup` turns it on. |

An extension you turn on adds its own command, such as `wiki jira`. `wiki extensions` lists the ones you have.
