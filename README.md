# llm-wiki

Your AI assistant forgets everything when a conversation ends. llm-wiki gives it a memory you can read: a small wiki of plain markdown pages for each project, kept up to date by the assistant itself.

It started with code, and it works the same for anything you come back to: research, notes, a client, the way your team runs its systems.

- **It answers from what you've already worked out.** Before answering, the assistant checks the wiki for the project you're in, and for any other project the work touches.
- **It saves what matters, on its own.** Decisions and why, corrections, root causes, research findings. Not a log of everything, and nothing you mark off the record.
- **It stays plain files.** One folder per project in `~/wikis`, readable in any editor or as an Obsidian vault. No database, no service. Keep its history with git, or let Obsidian Sync or iCloud carry the folder while llm-wiki keeps earlier versions on your computer.

![Asking the agent why the delivery queue is in Postgres and not Redis: it answers from the wiki, with the reason, the Redis trial that failed, the cost, and the page it read](docs/assets/chat-why.gif)

*A recorded answer from a real Claude Code session, on a made-up project. The session had never seen the decision being made: it read the wiki.*

## Start here

| How you work | Guide | What setup looks like |
|---|---|---|
| **Claude Code**: in a terminal, the Claude desktop app's **Code** tab, or an IDE | [Set up with Claude Code](docs/claude-code.md) | Install the plugin, then type `/llm-wiki:setup` and answer a few questions in the chat. About five minutes. |
| **Obsidian**, with or without git | [llm-wiki in Obsidian](docs/obsidian.md) | Get the `wiki` command, open your wikis as a vault, add llm-wiki's commands to Obsidian, and choose how your wikis are backed up. About ten minutes. |
| **Another agent or a chat app**: Codex, Antigravity, Cursor, Gemini CLI, Copilot, the desktop app's **Chat** tab, claude.ai, Microsoft 365 Copilot | [Set up with another agent](docs/other-agents.md) | Depends on the agent. About ten minutes. |
| **Joining a team** that already shares its wikis | [Teams](docs/teams.md#join-a-shared-collection) | Copy the team's collection to your machine, then follow the guide for your agent. |

Runs on macOS and Linux. Windows isn't supported on its own. WSL2 runs Linux, so llm-wiki may work there, but nobody has tested it.

## What it looks like

You ask in your own words, and the answer comes from what the wikis hold. Two more recorded answers, from the same made-up project:

<details>
<summary><b>"Give me today's stand-up update"</b></summary>

![Asking the agent for today's stand-up update: it answers with yesterday, today and blockers, drawn from commits, journal entries and the wikis](docs/assets/chat-standup.gif)

</details>

<details>
<summary><b>"What are my open tasks?"</b></summary>

![Asking the agent for open tasks: it lists two items from the wiki, one waiting on a teammate and one two days overdue](docs/assets/chat-open.gif)

</details>

The commands you can type yourself, such as `wiki status` and `wiki find`, are shown in [Using it](docs/using.md#everyday-use).

## What it does

### Remembers, so you stop re-explaining

- **Checks the wiki before answering.** The assistant reads the index of the wiki for the project you're in, and opens the pages that fit. *You stop re-explaining the same architecture, quirks and decisions to every new session.*
- **Saves what matters, without being asked.** Decisions and the reasons behind them, your corrections, root causes, research findings, at natural stopping points. *Knowledge that would vanish with the session survives it, and you don't have to remember to write it down.*
- **Turns notes into small linked pages.** Notes are compiled into one page per topic, listed in an index. A backlog, such as a newly seeded wiki, is compiled in one batch. *Answers come from a few short pages instead of rereading code, docs and old chats.*
- **Keeps itself honest.** Pages record when they were last checked, and against which commit. Before acting on a page, the assistant checks it against the code. Contradictions are flagged for you rather than overwritten, and a regular health check catches broken links and stale pages. *A confident wrong answer is worse than none.*

### Useful from day one

- **`wiki seed`** starts a repository's wiki from what it already has: its README, `CLAUDE.md` and `AGENTS.md`, Cursor and Copilot rules, Claude skills, `docs/`, and decision records. *The first question you ask in a new repository can already be answered from the wiki.*

### Shares knowledge across projects and people

- **One wiki per project, found by name.** A session in repository A that needs to know about repository B's client reads B's wiki. A product spread over several repositories gets one wiki. *What any session learned about a service is there for every session that touches it.*
- **A shared wiki for what holds everywhere:** shared libraries, tools, team conventions, how you like things done. Projects cite it instead of copying it. *A lesson that holds beyond one project is written down once, where every project can find it, and corrected in one place.*
- **One collection for the whole team.** It's a git repository: agents pull, commit and push, the two files every compile touches merge on their own, and a secret scan blocks any commit containing a key or token. *Your teammates' agents learn from yours, safely.*

### Stops the same mistake happening twice

- **Repeated corrections become rules.** When you correct the assistant, or reviewers flag the same thing again, it keeps count. After a few times, it proposes a fix, with the evidence: a line in the conventions, a note on how to use a shared library, a team skill, or a small script. Code is checked against the conventions before it's called done. *Review comments stop coming back.*
- **Team skills.** Procedures that keep coming up live in the wikis as Claude skills, shared with everyone who syncs the collection, and linked into Claude Code automatically. *One person works out the steps, and the whole team's agents follow them.*

### Reports on your work

- **Standups, written for you.** "Give me my standup" assembles yesterday, today and blockers from your commits across repositories, journal entries, and what the wikis learned. Past days can be filled in from Claude Code's session history. *No more reconstructing yesterday at 9:58.*
- **A weekly report.** Tokens per project, what each wiki gained, how often the wikis answered, and a "needs you" list: open contradictions, unanswered proposals, stale pages. *You can see whether it earns its keep, and what's waiting on you.*

### Watches the token bill

- **Reads little.** An index first, then a handful of short pages. Wiki reads came to about 2% of a week's new input tokens in real use.
- **Usage counts** show which wikis get opened, and which searches found nothing, so you can see what's missing.
- **Hands busywork to cheaper models:** test runs, file sweeps, boilerplate. Design, debugging and review stay on your best model. *Your expensive model's tokens go on the hard parts.*

### Looks after itself

- **Installs as a Claude Code plugin**, and sets itself up by asking you a few questions in the chat. It runs in the terminal, the desktop app's Code tab and IDEs.
- **Updates on its own.** New versions arrive in the background. When the rules change, your next session upgrades your wikis, commits the upgrade and tells you what changed.
- **Points every session at the right wiki** at startup. Right after a long session is compacted, it asks the assistant to save what the summary still holds.
- **Suggests features you haven't tried,** at most one per session, only when your own wikis show a reason. You can mute any of them.
- **A `wiki` command with tab completion** for status, standups, reports, seeding and setup.
- **Agents report what gets in their way,** if you opt in: one note a session about an llm-wiki bug or rough edge, which you can read and file as an issue. Private names and paths are scrubbed, and nothing is sent without your yes.

### Works with any agent, and with Obsidian

Everything is plain markdown, readable in any editor. The rules are a handbook any agent can follow, so Codex, Cursor, Gemini and Copilot work too, and a small local server lets the Claude desktop app's Chat tab use your wikis. Plugins for Claude Code, Codex and Antigravity, and a hook for Cursor, add the automatic parts: each session starts with its wiki loaded and pulled.

In Obsidian, your wikis are a vault. You read the pages there, type your own notes into an `inbox` folder, and run llm-wiki's commands from the command palette.

<!-- visual: vault screenshot -->

## Then

- **Take the tour.** Ask your assistant: "Give me the llm-wiki tour". It walks you through the features hands-on, on a made-up project, so your wikis aren't touched. About 10 minutes for the short version.
- [Using it](docs/using.md): what the assistant does on its own, what to say, and every feature above in detail.
- [llm-wiki in Obsidian](docs/obsidian.md): your wikis as a vault, your own notes through an inbox, and llm-wiki's commands inside Obsidian.
- [Teams](docs/teams.md): one shared collection for everyone.
- [Extensions](docs/extensions.md): Jira, Confluence, GitHub, GitLab and Jenkins, and commands of your own.
- [Troubleshooting](docs/troubleshooting.md): what a message means, and what to do about it.
- [Test llm-wiki with your agent](docs/agent-test.md): a scripted test for agents other than Claude Code, whose report tells the maintainer what breaks.
- [Maintaining the template](docs/maintaining.md): changing the rules, releasing.

## How it works

```mermaid
flowchart TB
    work["<b>You work with your agent</b>"]
    note["<b>A note is saved in raw/</b><br/>a decision, a fix, a finding"]
    inbox["<b>A note you type yourself</b><br/>in inbox/, taken in when a session starts"]
    page["<b>At the next pause, notes become pages</b><br/>in wiki/"]
    index["<b>Each page gets one line in index.md</b><br/>the short list of pages"]
    read["<b>The next session reads index.md</b><br/>and opens only the pages it needs"]
    work --> note
    inbox --> note
    note --> page
    page --> index
    index --> read
    read --> work
```

Each project has a wiki in `~/wikis`, named after its repository. When the session produces something worth keeping, the assistant writes a short dated note into that wiki's `raw/` folder. After it has answered you, at the first pause, it compiles waiting notes into small linked pages and lists them in `index.md`. Every session starts by reading that index, so answers come from compiled pages instead of rereading everything.

The rules the assistant follows are a handbook, `AGENTS.md`, copied into each wiki from this repository's `template/`. Any agent and any model can follow it. Nothing depends on one vendor.

This repository is the template, the `wiki.sh` script, and a Claude Code plugin. It is not a wiki itself.
