# Codebase map

A map of this repository for someone who hasn't opened the code: what each part is, how it gets run, how knowledge moves through it, what it depends on, and how it is built, tested and released. Written 2026-11-30 against commit `f8d6013`. The reasoning behind each part is in [Maintaining the template](maintaining.md).

## At a glance

llm-wiki is a template and a toolset, not a wiki. It ships the rules, the scaffold and the commands that let a coding agent keep a small markdown knowledge wiki for each project, in `~/wikis`. No knowledge is ever stored in this repository.

The mental model has three layers:

1. **A handbook** (`template/`) that tells any agent how to run a wiki: when to look things up, when to save a note, how to compile notes into pages. It is copied into every wiki.
2. **A command** (`wiki.sh`, installed as `wiki`) that does the mechanical work the handbook names: create a wiki, find the right one, save a note, sync with git, report, set up a machine.
3. **Integrations** that make agents use both without being told: a Claude Code plugin with session hooks, slash commands and a skill, an MCP server for sessions with no file access, extensions for outside services, and an Obsidian plugin.

| What ships | Where | Language |
| --- | --- | --- |
| The handbook and wiki scaffold | `template/` | Markdown |
| The `wiki` command | `wiki.sh`, `ui.sh` | Bash, with inline Python and awk |
| The compiled helper, `llm-wiki` | `cmd/`, `internal/` | Go, standard library only |
| Claude Code plugin | `.claude-plugin/`, `hooks/`, `commands/`, `skills/` | JSON, Bash, Python, Markdown |
| MCP server | `mcp/server.py`, `internal/mcp/` | Python, and Go |
| Extensions | `extensions/` | Python, standard library only |
| Obsidian plugin | `obsidian-plugin/` | JavaScript |
| The guided tour | `tour/` | Markdown and sample code |

llm-wiki has a release version, set in `.claude-plugin/plugin.json`. A release is a tag `v<version>`, which CI checks, tests (or finds already tested on `main`) and publishes before it moves the branch `stable` to it. Claude Code installs the plugin again only when that version changes, so a commit on `main` reaches people who follow `main` only when it changes the version, and people who follow `stable` only at a release.

## Repository layout

Two files hold most of the code: `wiki.sh` (about 18,300 lines, 742 functions) and its test suite `tests/smoke.sh` (about 19,600 lines). Everything else is small by comparison.

| Path | What lives there |
| --- | --- |
| `wiki.sh` | The whole `wiki` command: every subcommand, setup, sync, reports. Runs on bash 3.2 (macOS) and Linux. |
| `ui.sh` | "The kit": the only place colour and terminal layout are defined. Every command prints through it. llm-relay carries a byte-for-byte copy. |
| `cmd/llm-wiki/` | `main.go`, the entry point of the compiled helper. |
| `internal/` | The helper's Go packages, one per ported command, plus two that copy Python behaviours. |
| `go.mod`, `helper.lock` | The Go module (no dependencies), and the pinned compiler, source hash and per-platform SHA-256 of the released helper. |
| `template/` | The scaffold copied whole into a new wiki: `AGENTS.md` (core handbook), `rules/` (13 on-demand rule files), starter `links.md`, `open.md`, `patterns.md`, `repos.md`, and empty `raw/`, `wiki/`, `data/`. |
| `handbook-hashes.tsv` | Hashes of every released handbook file, so `upgrade` can tell an edited file from an old one. |
| `.claude-plugin/` | `plugin.json` (the Claude Code plugin manifest) and `marketplace.json` (the marketplace that lists it). |
| `hooks/` | The plugin's hook config and scripts, the Antigravity hook, and the `pre-commit` secret scan with its gitleaks rules. |
| `commands/` | Six slash commands: `compile`, `save`, `setup`, `standup`, `status`, `tour`. |
| `skills/llm-wiki/` | The Claude skill that finds, runs and scaffolds wikis. |
| `mcp/server.py` | The Python MCP server, used where there is no compiled helper. |
| `extensions/` | Five shipped extensions (`wiki-jira`, `wiki-confluence`, `wiki-github`, `wiki-gitlab`, `wiki-jenkins`) and two shared Python modules. |
| `obsidian-plugin/` | An Obsidian plugin that puts llm-wiki's commands inside Obsidian. |
| `scripts/` | Maintainer and setup scripts: helper build, gallery, handbook hashes, CI change filters, the release check (`release.sh`), plugin migration, Microsoft Copilot setup. `scripts/demos/` holds the terminal demos: `vhs` tapes, the made-up week of work their sandbox starts from, `build.sh`, which renders them into `docs/assets/`, `record.sh`, which a person runs to record a real agent's answers into `transcripts/`, and `chat.py`, which the chat demos use to replay them. |
| `tests/` | The smoke suite, its part checker, the size budget, the UI lint, the docs drift check, a pseudo-terminal runner, the Obsidian plugin test, and the output gallery. |
| `tour/` | The guided tour: `guide.md`, three sample wikis and a sample code repository. The Go under it is sample code, not part of the helper. |
| `docs/` | User guides (`claude-code`, `other-agents`, `using`, `teams`, `obsidian`, `extensions`, `troubleshooting`), and for maintainers `maintaining`, `conventions`, `agent-test` and this map. `docs/assets/` holds what the guides show: the Mermaid diagrams' sources and the rendered terminal demos. |
| `.github/workflows/` | Two workflows: `ci.yml`, for every pull request and push to `main`, and `release.yml`, for a pushed release tag `v*`. |
| `README.md`, `LICENSE` | The landing page, and the MIT licence. |
| `AGENTS.md`, `CLAUDE.md` | Instructions for an agent working on this repo. `CLAUDE.md` only imports `AGENTS.md`. |
| `CHANGELOG.md`, `NEWS.md`, `ROADMAP.md` | Handbook changes by version, user-visible changes outside the handbook, and what is planned or untested. |

Git ignores `bin/` (a locally built helper), `.local-work`, `__pycache__/` and editor files.

## Entry points

Almost everything ends up in `wiki.sh`. Most of the other entry points are thin: they work out where they are, call `wiki.sh`, and hand its output to whoever started them. Three never call it. The two tool-call hooks run `hooks/reminders.py`, which matches the session's reminders and writes `stats.csv` and `delegation-log.csv` itself, because they run before every tool call. `hooks/pre-commit` runs only git and gitleaks.

```mermaid
flowchart TB
  shell["<b>A shell</b><br>a person or an agent<br>runs a wiki command"]
  plugin["<b>Claude Code plugin</b><br>session hooks, slash<br>commands, the skill"]
  mcp["<b>MCP client</b><br>desktop app Chat tab,<br>no file access"]
  other["<b>Other starters</b><br>Codex, Antigravity,<br>Cursor, Obsidian, cron"]
  subgraph wikish["wiki.sh, the wiki command"]
    direction LR
    bash["<b>About 50 commands, in Bash</b><br>routing, capture, sync, setup, reports<br>always present, and the fallback for every port"]
    helper["<b>llm-wiki helper, in Go</b><br>ports of which, find, status, capture, MCP<br>optional: used only when its protocol matches"]
    bash --> helper
  end
  template["<b>template/</b><br>the handbook, copied<br>into each new wiki"]
  ext["<b>Extensions</b><br>Jira, Confluence,<br>and three CI systems"]
  coll["<b>A collection</b><br>~/wikis: one wiki per<br>project, plain files"]
  state["<b>Machine state</b><br>settings, logs and<br>the downloaded helper"]
  shell --> wikish
  plugin --> wikish
  mcp --> wikish
  other --> wikish
  wikish -- copies --> template
  wikish -- runs --> ext
  wikish -- reads and writes --> coll
  wikish -- reads and writes --> state
```

Callers sit on top, the command in the middle, and what it copies, runs, reads and writes below. The Go helper sits inside `wiki.sh`: nothing calls it directly.

| Entry point | Started by | What it does |
| --- | --- | --- |
| `wiki.sh <command>` | A person or an agent at a shell. With the plugin, `wiki link` puts it on the PATH as `wiki`. From a clone, a link made by hand does: `ln -s <clone>/wiki.sh ~/.local/bin/wiki`. | About 50 commands, listed by `wiki --help`. A name it doesn't know is tried as an extension. |
| `wiki.sh __<name>` | The hooks, other agents' plugins, extensions, tab completion and `wiki.sh` itself, never a person. | Seventeen internal commands. The session hook calls `__collection`, `__helper-auto`, `__place`, `__reminders`, `__recall`, `__notice` and `__offer`, and the message hook calls `__prompt-hook`. Codex and Antigravity each have a start and a message command, and Cursor has a start command. Extensions call `__notice` and `__notify`, and `wiki.sh` starts `__ext-run` in the background to run an extension for an event. `__complete` answers tab completion, and `__push-advice` exists for the tests. |
| `hooks/session-start.sh` | Claude Code, at startup, resume, `/clear` and after compaction. | Finds the wiki that covers the session's repository, names it, says how many notes wait, and tells the session to read its handbook, which has the agent run `wiki start`. It also keeps the `wiki` command pointing at the current plugin folder, writes the session's reminders, fetches the helper in the background, and starts the extensions' tick in the background when one could be on and the settings and data folders are in their default places, which a project's settings can't move. |
| `hooks/user-prompt.sh` | Claude Code, on every message the user sends. | Runs `wiki.sh __prompt-hook`, which searches the wikis for the message's words and hands back the pages and notes that fit, plus any lines an extension left for this repository. |
| `hooks/pre-tool-use.sh` | Claude Code, before `Read`, `Glob`, `Grep`, `Bash`, `Edit`, `Write`, `NotebookEdit`, `MultiEdit`, `Agent`, `Task`, `WebFetch`, `WebSearch` and MCP tool calls. | Runs `reminders.py`: gives the wiki's reminders that apply to this call, logs a read of a wiki page to `stats.csv`, and logs the start of a handoff to `delegation-log.csv`. |
| `hooks/agy-hook.sh` | Antigravity's tool-call hooks. | The same `reminders.py`, with Antigravity's reply shapes. |
| `hooks/pre-commit` | Git, in a wiki's repository. `wiki.sh` installs it there. | Refuses a commit that plants a git repository inside a wiki, then scans for secrets with gitleaks. |
| `commands/*.md` | The user, as `/llm-wiki:compile`, `save`, `setup`, `standup`, `status`, `tour`. | All but `save` run one `wiki.sh` command first and tell the agent what to do with its output. `status` and `compile` both run `wiki.sh status` (the agent does the compiling itself), `setup` runs `setup --guide`, and `standup` and `tour` run the command of their name. `save` is instructions for the agent alone. |
| `skills/llm-wiki/SKILL.md` | Claude, when a wiki or knowledge base is in play. | Finds, runs and scaffolds wikis without being asked. |
| `wiki mcp` | An MCP client, such as the Claude desktop app's Chat tab. | A stdio MCP server with eight tools: `wiki_list`, `wiki_start`, `wiki_search`, `wiki_read`, `wiki_status`, `wiki_capture`, `wiki_new`, `wiki_feedback`. The Go helper serves it when present, `mcp/server.py` otherwise. |
| `llm-wiki <subcommand>` | `wiki.sh` only. | The compiled helper. Eleven subcommands: `protocol`, `report-tokens`, `report-tokens-gemini`, `standup-activity`, `journal-backfill`, `which`, `find`, `status`, `capture`, `feedback-add`, `mcp`. |
| `extensions/wiki-<name>` | `wiki <name>`, or `wiki.sh` on a `sync` or `tick` event. | One integration each: Jira, Confluence, GitHub Actions, GitLab CI, Jenkins. |
| The tick schedule | A LaunchAgent on a Mac, a systemd user timer on Linux, or a crontab line. Off until `wiki extensions schedule on`. | Runs the `tick` event with no session open. |
| Background compile | Session start, when `wiki compile on` is set. | Starts a headless agent (`claude` by default) to compile a wiki's waiting notes. The agent reads the collection (`compile_scope`) and edits only its wiki's pages, data and four ledger files, in Claude Code's default permission mode, reads no settings file, gets a short list of variables (`compile_agent_env`), and `wiki.sh` runs only the compile's commands for it, on that wiki (`compile_only_this`). It runs in a session of its own (`compile_session`, through `python3`), whose process group is stopped as soon as it ends. Before the lock is freed, `compile_after` checks what it changed in its wiki's folder, against a listing made before it started, and what git runs or reads in the repository that holds the wiki; what other sessions change elsewhere in the collection isn't its business. A run that changed what a compile never writes is held: it is listed in `~/.local/state/llm-wiki/compile/held`, its wiki's sync refuses until `wiki compile <wiki> --clear` at a terminal, no compile starts for it, and no sync in its repository stages `WIKIS.md` or `.gitignore`. `compile_discard` puts back what a failed run changed, from git or the history, copying it first beside the run's log. Then, unless the run is held, the script itself runs `wiki lint`'s mechanical checks on the wiki, with no agent, and records what they found in the run's log and how many in its row of `runs.csv`, which `wiki compile` shows. |
| `obsidian-plugin/main.js` | Obsidian, when the user picks one of its commands. It also counts the waiting notes for the status bar on its own: when the vault opens, every five minutes, and after each command. | Runs the `wiki` command with `WIKIS_DIR` set to the vault. The count is `wiki pending --keep-inbox`, which changes nothing. |

Codex and Antigravity each get a small plugin that `wiki setup` writes into the tool's own settings folder (`~/.codex/llm-wiki`, `~/.gemini/config/plugins/llm-wiki`). Its hooks call back into `wiki.sh` for session start and for the search on each message. Antigravity's tool-call hooks run a copy of `hooks/agy-hook.sh` kept in that plugin. Cursor loads the Claude Code plugin itself when that is installed, and runs its session hook from the same copy. Without the plugin, `wiki setup` adds a session-start hook to `~/.cursor/hooks.json` that runs `wiki.sh __cursor-start`.

## Main modules

There are five modules: the `wiki.sh` command, the Go helper that shadows part of it, the handbook, the extensions, and the terminal kit.

### wiki.sh, by area

`wiki.sh` is one file. Nearly every command is a `cmd_<name>` function, and a dispatcher at the bottom routes to it. `collections` and `permissions` are written out in the dispatcher, and `upgrade` is `cmd_upgrade_one` and `cmd_upgrade_all`. Inline Python and awk do the text-heavy work.

| Area | Commands | Responsible for |
| --- | --- | --- |
| Start-up and safety | (runs before every command) | Clears git's environment variables so no command acts on a repository other than the folder's own. Makes every git it starts refuse a folder that only looks like a repository (`safe.bareRepository=explicit`, which needs git 2.38). Turns the symlinks git tracks in a collection into plain files (`links_off`), so a link pushed to a shared collection can't point a note at a file outside it. Then it picks the collection, loads `ui.sh`, and finds a helper it can trust. |
| Collections and routing | `init`, `new`, `collections`, `which`, `list`, `cover`, `uncover`, `workflows` | Creating wikis from `template/`, and deciding which wiki covers a repository or folder. |
| Health | `status` | One row for each wiki (handbook version, notes waiting, lock state), then a to-do list for the machine: setup gaps, hook failures in the last week, unseen news, extensions that aren't ready. Every item ends with its fix. |
| Session start | `start`, `inbox`, and the `__` commands the hooks call | Pull, print the indexes and what waits, take in notes typed into an inbox, recall pages for a message. |
| Capture and compile | `capture`, `pending`, `lock`, `unlock`, `compile`, `log`, `index`, `lint`, `pages`, `stale` | Saving notes into `raw/`, the compile lock, the bookkeeping a compile needs, and background compile by a headless agent. |
| Sync | `sync`, `history` | Commit one wiki's folder, push, pull with a merge when the push is refused or there was nothing to push, and settle page clashes. `history` keeps versions for a collection that is not a git repository. Sync keeps the secret scan's hook up to date, and scans commits no hook scanned before they are pushed. `init --git`, `new --git`, `setup git` and `upgrade` install the hook. |
| Seeding | `seed`, `harvest` | Starting a wiki from a repository's own docs, and from Claude Code's memory notes. |
| Search and usage | `find`, `stats` | Keyword search across wikis, and how often the wikis answered. |
| Tracking | `patterns`, `open`, `deps`, `feedback`, `tips`, `skills` | Recurring feedback, open items, which repository uses which, notes about llm-wiki itself, feature suggestions, team skills. |
| Journal and reports | `journal`, `standup`, `report`, `delegation` | The work journal, standup material, the weekly report with token tables, the handoff log. |
| Machine setup | `setup`, `uninstall`, `link`, `claude`, `permissions`, `completion`, `obsidian`, `mcp`, `tour` | Everything a person configures once: the `wiki` command, each agent's plugin or hook, permissions, the Obsidian vault, the tour's sandbox. |
| Staying current | `update`, `upgrade`, `news`, `helper` | Updating llm-wiki itself, bringing each wiki's handbook up to the template's, printing unseen news, fetching the helper. |
| Extensions | `extensions`, and any `wiki <name>` | Listing, turning on, setting up and running extensions, their `sync` and `tick` events, the schedule, and the lines they leave for sessions. |

### The compiled helper

`wiki.sh` is being ported to Go one command at a time. The helper is optional: `wiki.sh` uses it only when it answers with the protocol number `wiki.sh` expects (28 today, set in both `cmd/llm-wiki/main.go` and `wiki.sh`), and otherwise runs its own Bash and Python. So every ported command exists twice and must print the same bytes. The MCP server is the one exception: its two versions must give the same replies compared as JSON, and their bytes differ. A helper that is unsure of an input returns an error and the Bash answers.

| Package | Ports | Notes |
| --- | --- | --- |
| `internal/routing` | `wiki which` | Also gives `find` and `status` the order of the wikis. |
| `internal/find` | `wiki find` | Index lines, then page text, then uncompiled notes. |
| `internal/status` | The table of `wiki status` | The slow half only. Setup lines stay in Bash. |
| `internal/capture` | `wiki capture` | The first port that writes. |
| `internal/feedback` | `wiki feedback add` | List, show, send and dismiss stay in Bash. |
| `internal/standup` | The body of `wiki standup` | Options, dates and `--save` stay in Bash. |
| `internal/backfill` | The digest of `wiki journal backfill` | Reads Claude Code and Antigravity session history. |
| `internal/tokens` | Both token tables of `wiki report` | Claude Code transcripts and Gemini conversations. |
| `internal/mcp` | The MCP server | The one command that stays up, so it cannot fall back partway. |
| `internal/pyjson`, `internal/pyos` | (support) | Copies of Python behaviours the ports must match: `json.dumps` lengths, `os.path`, `fnmatch`, `datetime`. |

### The handbook

`template/AGENTS.md` (version 49) is the core every session loads. It names when to query, capture, compile and lint, and points to `template/rules/` for the rest. Each rules file is read only when the work calls for it: `compile`, `conflicts`, `lint`, `peers`, `sync`, `journal`, `patterns`, `open`, `delegation`, `workflows`, `extensions`, `dependencies`, `feedback`.

### Extensions

An extension is an executable named `wiki-<name>`. Comment lines near its top declare what it is: `wiki-extension:` (its description), `wiki-events:` (`sync`, `tick`), `wiki-setup:`, `wiki-settings:`, `wiki-detect:`. Shipped ones are off until `wiki extensions add <name>`. A person's own go in `~/.local/share/llm-wiki/extensions`.

| Extension | What it does | Reaches the service through |
| --- | --- | --- |
| `wiki-jira` | Checks the tickets that open items wait on, and notes the ones that finished. Never writes to Jira. | HTTPS from Python |
| `wiki-confluence` | Watches pages and notes changes in a wiki. Can publish a wiki to a space, if chosen. | HTTPS from Python |
| `wiki-github` | Says which GitHub Actions runs fail and why, and notes the fix. | The `gh` program |
| `wiki-gitlab` | The same for GitLab CI. Read only. | The `glab` program |
| `wiki-jenkins` | The same for a Jenkins job. | HTTPS from Python |

`ci_common.py` holds what the three CI extensions share, and the test for a person at a terminal (`at_a_terminal`, `person_only`) that all five use before they turn on what runs with nobody watching. `tls_trust.py` holds the certificate authorities a user chose to trust, for a company proxy.

### The kit

`ui.sh` (kit version 4) defines every piece a command prints with: questions, stages, items, tables, cards, waits. No other script may use a colour code. [conventions.md](conventions.md) is its rule book.

## Data flow

Knowledge moves in a loop: a session saves a note, a compile turns notes into pages, a sync shares them, and the next session starts from the index. Writes are split in two so that many sessions can share one wiki safely.

```mermaid
flowchart LR
  session["<b>A session</b><br>agent and handbook"]
  raw["<b>raw/</b><br>notes, never edited"]
  wiki["<b>wiki/ + index.md</b><br>compiled pages"]
  remote["<b>Git remote</b><br>the shared copy"]
  otherin["<b>Other ways in</b><br>seed, harvest, the inbox,<br>extensions, the MCP server"]
  session -- "capture<br>any session, any time" --> raw
  raw -- "compile<br>one session, under the lock" --> wiki
  wiki <-- "sync<br>commit, push,<br>pull when it must" --> remote
  otherin --> raw
  wiki -- "wiki start prints index.md,<br>and each message recalls matching pages" --> session
```

Capture only adds a file, so it needs no lock. Compile changes shared files, so one session does it at a time.

1. **Session start.** `wiki start` finds the wiki that covers the repository, pulls, and prints that wiki's index, each shared wiki's index, the `For agents` and `Tools` sections, and what waits. In Codex, Antigravity and Cursor the hook runs it and hands over its output. In Claude Code the hook only names the wiki, says how many notes wait, and tells the session to read the handbook, which has the agent run `wiki start`.
2. **Query.** The agent picks pages from `index.md` by their one-line summaries and reads up to five. In Claude Code, each message the user sends also brings back the pages and notes its words match. Each lookup is one line in `stats.csv`.
3. **Capture.** At a stopping point the agent pipes a note to `wiki capture <wiki> <slug>`. It becomes one new file in `raw/`, named from the UTC clock. Nothing else is touched.
4. **Compile.** At a pause, or once five notes wait, one session takes `.compile-lock`, folds the notes into pages under `wiki/`, updates `index.md` in place from the pages' frontmatter (`wiki index`), and appends an entry to `log.md` for each note. That log entry is what marks a note compiled. With `wiki compile on`, session start hands this to a headless agent in the background.
5. **Sync.** `wiki sync` commits that wiki's folder, the pre-commit hook scans the commit for secrets, then it pushes. It pulls, with a merge, only when the remote refuses the push or there was nothing to push. `index.md` and `log.md` merge by union. A page two machines both changed is joined by rule where that needs no judgment: the later date, the sources of both. One that can't be joined takes the other machine's version, and this machine's is saved as a note in `raw/` for the next compile. A few clashes, such as `wiki/conventions.md` or a page one machine removed, stop the sync for a person to settle.
6. **Events.** After a sync that changed a wiki's files, and on the tick, extensions that are on and ask for that event get a turn. The tick comes when `wiki start` runs at session start, at most once in 24 hours for each extension unless set otherwise, and from a timer only after `wiki extensions schedule on`. An extension may save a note (a ticket finished, a CI failure fixed) or leave a line for the next session in that repository.

### Side flows

| Flow | Reads | Produces |
| --- | --- | --- |
| Standup | Commits across repositories, journal entries, wiki logs and notes, uncommitted and unpushed work, open `Check` and `Conflict` callouts on pages | Raw activity that an agent writes up |
| Weekly report | Claude Code and Antigravity session transcripts, `stats.csv`, each wiki's log | Tokens per project, what the wikis gained, hit rate, a needs-you list |
| Feedback patterns | `Feedback:` lines in notes | Tallies in `patterns.md`, and a proposed fix once a pattern repeats |
| Handbook upgrade | `template/`, `handbook-hashes.tsv` | New handbook files in each wiki, with edited ones kept |
| Reminders | `## Reminders` in a wiki's `wiki/conventions.md` | A rule handed to the session at the tool call it applies to |

## State and storage

Nothing is kept in this repository and there is no database or service. All state is plain files on the user's machine: the collection with its wikis, llm-wiki's own folders, and the wiring that setup writes into other tools' files.

### A collection

A collection is a folder of wikis, `~/wikis` by default. `WIKIS_DIR` overrides it, and `~/.config/llm-wiki/collections` can list more, each with rules that pick it for a repository by folder or remote URL. A collection can be one git repository, which is how a team shares it.

| In the collection | What it is |
| --- | --- |
| `WIKIS.md` | Marks the folder as a collection. |
| `<wiki>/` | One wiki per project, named after its repository. |
| `global/` | The shared wiki, for knowledge that holds everywhere. |
| `journal/` | The user's work journal: `config`, one file per day, `backfill.md`. Personal, not a wiki. Git ignores it unless the journal's `commit` setting is yes. |
| `inbox/` | Notes the user typed by hand, for the shared wiki. A wiki can have an `inbox/` of its own. Each note is moved into its wiki's `raw/` at session start, when waiting notes are counted or compiled, or by `wiki inbox`. |
| `stats.csv` | One line per page read, search or recall: date, wiki, result (`hit`, `search-found`, `search-none`, `recall-found`), and the word searched for. Git ignores it. |
| `delegation.md`, `delegation-log.csv` | The user's handoff preferences and the log of handoffs. Git ignores both. |

### A wiki

| In a wiki | What it is | Who writes it |
| --- | --- | --- |
| `AGENTS.md`, `rules/` | The handbook, copied from `template/`. | `wiki new`, `wiki upgrade` |
| `raw/` | Dated notes and source documents. New files only, never edited. | Capture, by any session at any time |
| `wiki/` | Compiled pages, each with a `verified` date, and a `commit` stamp when its claims were checked against the repository's code. | Compile, by one session under the lock |
| `index.md` | One line per page. Every session reads it first. | Compile |
| `log.md` | Append-only record of ingests and lints. | Compile |
| `open.md`, `patterns.md` | Open items, and recurring feedback tallied toward a fix. | Compile |
| `links.md`, `repos.md` | The shared wikis it falls back to, and the repositories it covers. | Both are copied from `template/` when the wiki is made, with `links.md` pointed at the collection's shared wiki. After that the user edits `links.md`, and `wiki cover` and `wiki uncover` edit `repos.md`. |
| `data/`, `skills/` | Structured data (CSV, SQLite), and team skills. | Agents |
| `.compile-lock` | Who is compiling now. Git ignores it. | `wiki lock` |

The scaffold's `.gitattributes` marks `index.md` and `log.md` for a union merge, so two people's compiles merge without a conflict.

Every write to `.compile-lock` itself happens under a guard folder, `.compile-lock.d`, held for a moment by `lock_write` in `wiki.sh`, and one left by a killed process is taken over after a minute under `.compile-lock.take`. The new lock is written to `new` inside the guard and renamed over the old (`lock_put`), so a reader never finds it empty. There are two more locks besides `.compile-lock`. A sync, and the pull at session start or update, hold `llm-wiki-sync.lock` inside the collection's `.git`, so two sessions' syncs take turns; one older than five minutes is stale. A settings or state file that several sessions may rewrite, such as `tips`, `extensions-on` or the journal's `config`, is changed under a lock folder beside it, `<file>.lock.d`, through `state_locked` and `state_rewrite` in `wiki.sh`, and the tool-call hook (`hooks/reminders.py`) takes the same folder for `delegation-log.csv`. One left by a killed process is taken over after 30 seconds. An extension's run for an event holds `<key>.running` in its state folder (`ext_lock`), so it runs once at a time: its claim holds the run's token, so a run whose lock was taken over while it slept stops at its next round and leaves the lock as it is, and a wiki whose key an older version named otherwise holds the old key's lock too. The CI extensions also take an `flock`, through `state_lock` in `ci_common.py`, on a file in their state folder: `state.lock` while they change `state.json`; `notes-held.lock` while they read or change the notes kept for a later tick, and `notes-retry.lock` for as long as one tick tries those notes again; and `settings.lock` around every write of the settings file, and around a change made from what it holds, such as a watch or an unwatch (`conf_lock`, which a process may take again inside, and never with another of these held). Every one of these folders is taken with `dir_take` and given back with `dir_give`: the holder is the one that makes the claim file `held` inside it. Making the folder is not proof, because the `mkdir` of some systems (the Rust coreutils, Ubuntu 25.10 on) says yes to two commands at once. A stale one is removed by `dir_takeover`, which holds a second folder, the lock's name ending in `.take`, while it looks at the age again, so two that find it stale never both go on. The hook makes the same claims with `O_EXCL`, and the helper makes one in `tips.lock.d` when it records a `find`; its takeover folder, `tips.lock.take`, has no claim yet. A folder with no claim in it, as an older version holds one while it runs, is still waited for and still taken over when stale, though an older version and this one meeting on such a `mkdir` can both hold it. A sync leaves the claim of a lock folder out of its commit, for a wiki whose `.gitignore` doesn't name the folder.

### The machine

| Folder | Holds |
| --- | --- |
| `~/.config/llm-wiki/` | Settings: `collections`, `setup` (which setup steps were answered), `compile`, `helper`, `feedback`, `tips`, `palette`, `theme`, `extensions-on`, `extensions-tick`, shell completion, and each extension's settings such as `atlassian` and `jira`. |
| `~/.local/state/llm-wiki/` | State that is never synced: `hooks.log`, `last-run/` (an empty file per Claude Code hook, and `claude-session` for a wiki command run from a Claude Code session, whose times say when each last ran, and `claude-session-first`, made by the first such command and never touched again), `reminders/` (per session), `recall/`, `compile/` (run logs and `runs.csv`), `history/` (snapshots for wikis with no git), `notices/` and `offers/` (lines waiting for a session), `feedback/`, `extensions/`, `news-seen`, `schedule.log`. |
| `~/.local/share/llm-wiki/` | `helper/` (downloaded helper binaries, each with a `.verified` note of what was checked) and `extensions/` (the user's own extensions). |
| `~/.claude/plugins/data/<plugin>/bin/wiki` | A stable `wiki` command for plugin users. It survives plugin updates, which replace the plugin's own folder. |
| Other tools' own files | What `wiki setup` puts there: the wiki line in `~/.claude/CLAUDE.md`, allow rules in `~/.claude/settings.json`, links to team skills in `~/.claude/skills`, a plugin under `~/.codex/llm-wiki` and under `~/.gemini/config/plugins/llm-wiki`, a hook in `~/.cursor/hooks.json`, the MCP entry in the Claude app's `claude_desktop_config.json`, the `wiki` link and a completion line in the shell profile, a `pre-commit` hook in the collection's `.git/hooks`, and the tick's LaunchAgent, timer or crontab line. `wiki uninstall` undoes these and says what it leaves. Wikis are kept. |

The `XDG_CONFIG_HOME`, `XDG_STATE_HOME` and `XDG_DATA_HOME` variables move the first three. The one exception is `obsidian-command`, which is always at `~/.config/llm-wiki/`, where the Obsidian plugin looks for it. Secrets are never stored: an extension's settings hold a command that prints a token from the keychain, not the token. The Jira, Confluence and Jenkins extensions send that token only to an address the same settings give, and follow a redirect only to the address they sent to. An address from the environment, such as `JIRA_URL`, that names none of them stops the run before the command is run, unless the token is in the environment too, and the email or user as well where the files set one: each extension's `env_address_refusal`. At such an address (each extension's `elsewhere()`) no other setting from the files is used, no event runs, and a typed command only reads: Confluence publishes nothing, and `jira check --close` and `confluence check --save` are refused. The GitHub and GitLab extensions never see a token: `gh` and `glab` keep one for each host.

## External dependencies

The repo has no package manifest with third-party libraries. The Go module has no requirements, and every Python file uses the standard library only. What it depends on is programs on the machine.

### Needed to run

| Program | Used for | If it is missing |
| --- | --- | --- |
| `bash` 3.2 or later | `wiki.sh`, the session hook, the tests. Written to run on Apple's bash 3.2. | Nothing runs. |
| `git` | Sync, routing by remote, standup commits, updating a clone. Version 2.38 adds a safety setting the tool asks for. | Wikis work as plain folders, with no sync and no earlier versions. `wiki history`, for a collection that is not a git repository, needs git too. |
| `python3` | Inline scripts in `wiki.sh`, `reminders.py`, `mcp/server.py`, every extension. | The reminder and recall hooks do nothing, and commands that need it say so. |
| Standard tools | `awk`, `sed`, `grep`, `sort`, `cut`, `tr`, and `shasum`, `sha256sum` or `openssl` for hashes. | Assumed present. |

### Optional

| Program or service | Used for |
| --- | --- |
| `gitleaks` | The secret scan in `pre-commit` and before a push. Without it a commit is marked unscanned and `sync` will not push it. |
| `claude` | Updating the plugin, validating it, and the default agent for background compile. |
| `go` | Building the helper locally. Nobody needs it: a release is downloaded instead. |
| `curl` | Downloading the released helper from GitHub releases. |
| `gh`, `glab` | The GitHub and GitLab extensions, and filing a feedback note as an issue. |
| `codex`, Antigravity, Cursor | The other agents `wiki setup` can wire up. |
| `security` (macOS) | The keychain: the default command the Jira, Confluence and Jenkins extensions read their token with, and the company certificates `wiki extensions certs` offers to trust. |
| `brew`, `ssh` | Setup offers to install `gitleaks` with Homebrew. Git reaches an SSH remote through `ssh`, and setup's push check sets its options. |
| `node`, `npx` | The Obsidian plugin's test, and Microsoft's Agents Toolkit for `wiki setup microsoft-copilot` (version pinned in the script). |
| `launchctl`, `systemctl`, `crontab` | The tick schedule. |
| `iconv`, `open`, `xdg-open`, `osascript`, `notify-send` | Cleaning text for the hook, opening Obsidian, desktop notifications. |
| `vhs` | For a maintainer only: rendering the terminal demos in `docs/assets/` with `scripts/demos/build.sh`. Its `--dry-run` needs only `python3`, which the demo sandbox's fixtures need too. |

### Services it talks to

| Service | Who talks to it | Direction |
| --- | --- | --- |
| The collection's git remote | `wiki sync`, `wiki start` | Pull and push |
| GitHub releases of this repository | `wiki update`, `wiki helper fetch`, session start | Download, checked against `helper.lock` |
| Claude Code's plugin marketplace | `wiki update` | Download |
| Jira, Confluence, Jenkins | Their extensions | Read. Confluence publish writes, if chosen. |
| GitHub Actions, GitLab CI | Their extensions, through `gh` and `glab` | Read. The GitHub extension also pushes a fix and opens a pull request, only for a clone where a person ran `wiki github fix on`. |
| This repository on GitHub | `wiki update` from a clone, and `wiki feedback send` | A git pull. Feedback files an issue through `gh`, or opens the filled-in issue form in a browser, only after the user says yes at a terminal. |
| GitHub's API, npm, Microsoft 365 | `wiki setup microsoft-copilot`, which runs `scripts/microsoft_copilot_setup.py` | Creates a GitHub App that can only read one wiki repository, downloads Microsoft's Agents Toolkit, and provisions a Copilot agent that reads the wiki through GitHub's MCP server. |

It also reads local files other tools own: Claude Code's session transcripts and memory notes, and Antigravity's conversations, for the token report, the journal backfill and `harvest`.

### Sibling repository

[llm-relay](https://github.com/broxgit/llm-relay) was split out of this repo. It carries a byte-for-byte copy of `ui.sh`, and `wiki relay` here is a stub that points to it.

## Build

Only the Go helper is built. The shell, Python, Markdown and JavaScript all run as they are, with no build step, bundler or generated code.

| What | Command | Result |
| --- | --- | --- |
| A local helper | `go build -o bin/llm-wiki ./cmd/llm-wiki` | `bin/llm-wiki`, which git ignores. `wiki.sh` prefers it over a downloaded one. |
| The release helper, all platforms | `scripts/helper.sh build <dir>` | `llm-wiki-<platform>` for `darwin-arm64`, `darwin-amd64`, `linux-amd64`, `linux-arm64`. |
| The lock | `scripts/helper.sh lock` | Rewrites `helper.lock`. Run it after any change under `cmd/` or `internal/`, tests aside, or to `scripts/helper.sh`, and commit the result. |
| The check | `scripts/helper.sh check` | Builds and fails unless the bytes match `helper.lock`. CI runs it. |

### Why the lock matters

The build is reproducible: the same source, compiler and flags give the same bytes on any machine. `helper.lock` records three things in the same commit as the source.

- **The compiler**: `go1.26.3` today. `go.mod` says only `go 1.22`, the language level.
- **A source hash**: twelve hex digits over everything that decides the bytes: the compiler, the build flags, `scripts/helper.sh` itself (which holds how the helper is built), `go.mod` (and `go.sum`, once there is one) and every non-test Go file under `cmd/` and `internal/`. The hash names the release, so a branch that builds other bytes from the same Go can't take its name first.
- **A SHA-256 per platform** of the built binary.

The flags strip everything that varies by machine: `-trimpath`, `-buildvcs=false`, `-ldflags='-s -w -buildid='`, with `CGO_ENABLED=0`. The build also sets every Go setting the environment could (`GOAMD64`, `GOARM64`, `GOFIPS140`, `GOEXPERIMENT`, `GOFLAGS`), with `GOENV=off` and `GOWORK=off`, so neither CI's workflow nor a machine's go env file changes the bytes. A user's `wiki.sh` downloads the release named by its own lock's source hash and keeps it only if the SHA-256 matches. So a download is trusted no further than the code already running, and no binary lives in git.

### How wiki.sh picks a helper

1. One built in the checkout, at `bin/llm-wiki`.
2. The release its `helper.lock` names, under `~/.local/share/llm-wiki/helper/`, only while its bytes have the SHA-256 the lock gives.
3. The newest older release on the machine that speaks the same protocol, by when it was downloaded, and only one that was checked against its own lock then and hasn't changed since. A folder there that `wiki.sh` didn't fetch is never run.
4. None: the Bash and Python run instead.

A download is hashed once. `helper_fetch` writes `.verified` beside the binary: the SHA-256 it checked, and the file's size, modification time, inode and change time. A later run compares those with one `stat` (about 2 ms) and hashes again only when they differ, so a binary rewritten in place, or replaced, is checked before it runs. A release fetched before `.verified` existed is hashed against the lock on its first use. An older one with no `.verified` is no longer used. The stamp guards against a file that changed, not against a person who can write that folder: they can write the stamp too, and `wiki.sh` itself.

`LLM_WIKI_NO_GO=1` makes `wiki.sh` ignore the helper, `LLM_WIKI_GO=<path>` points it at another build, and `LLM_WIKI_HELPER_DIR` at another folder of downloads. A command typed at a terminal or in an agent's shell says so on stderr, a line for each. An MCP server says it once on its own stderr, and the `wiki.sh` it runs for a tool doesn't, so no reply carries the line: `cmd_mcp` exports its own process id as `LLM_WIKI_MCP_PID`, and a `wiki.sh` whose parent has that id stays quiet. A value set ahead of time can't name a process that doesn't exist yet. The hooks don't take it: `hooks/session-start.sh` and `hooks/user-prompt.sh` unset `LLM_WIKI_GO`, `LLM_WIKI_EXTENSIONS_DIR` and `LLM_WIKI_HELPER_DIR` before they start anything, because a project's settings can add to a hook's environment. They also export `LLM_WIKI_HOOK_RUN=1`, and the top of `wiki.sh` marks a hook's run in one place: that variable, the other agents' hook commands (`__codex-start`, `__agy-start`, `__cursor-start` and the `__*-prompt` ones) and the commands only a hook calls (`__offer`, `__recall`). A hook's run drops the three, and the variables that name the system's tools for the smoke tests (`LLM_WIKI_LAUNCHCTL`, `LLM_WIKI_SYSTEMCTL`, `LLM_WIKI_CRONTAB`, `LLM_WIKI_OSASCRIPT`, `LLM_WIKI_NOTIFY_SEND`, `LLM_WIKI_TEST_OS`): a session's start runs the extensions due a tick, and one can show a notification. It exports the mark, so what it starts is a hook's run too, takes its extensions from the usual folder whatever `XDG_DATA_HOME` says (`EXT_DIR`), and ticks only with `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_STATE_HOME` at their usual places (`ext_usual_dirs`). That doesn't make a hook safe from whoever sets its environment: `XDG_DATA_HOME` still moves the helper folder, `XDG_CONFIG_HOME` the compile agent's setting, `BASH_ENV` runs code in any bash, and a changed `HOME` moves everything. A hook gets its helper from the checkout or the release, and its extensions from the usual folder, which is where the smoke tests put theirs, under a home of their own.

### Other generated files

| File | Regenerate with | A test fails when it is behind |
| --- | --- | --- |
| `tests/gallery/` | `scripts/gallery.sh` | Yes |
| `handbook-hashes.tsv` | `scripts/handbook-hashes.sh` | Yes |
| `tests/budget.tsv` | `tests/budget.sh --update` | Yes |
| `docs/assets/*.gif` | `scripts/demos/build.sh`, which needs `vhs`. `--dry-run` runs each tape's commands without it. | No. CI doesn't render them. |

## Tests and CI

One large smoke suite covers the shell, the hooks, the extensions and the helper's parity with Bash. Go unit tests cover the helper's packages. CI runs both on every pull request, except one that changes only files nothing reads.

### What exists

| Test | What it checks | How to run |
| --- | --- | --- |
| `tests/smoke.sh` | 80 named sections of end-to-end checks against `wiki.sh`, the hooks, the secret scan, each extension, the MCP servers and the plugin setups. Everything runs in a temp folder with its own `HOME`, so real wikis are never touched. | `tests/smoke.sh --section "<name>"` for one section, `--list` to name them, `--part <n>` for a CI part, no option for everything. |
| Helper parity | Inside the smoke suite: when `go` is installed it builds the helper and compares each ported command's output with the Bash, and the two MCP servers' replies as JSON. | Runs with the sections that cover a ported command. |
| Go unit tests | 15 test files across `cmd/llm-wiki` and `internal/`. | `go test ./cmd/... ./internal/...`, with `gofmt -l cmd internal` and `go vet ./cmd/... ./internal/...`. Name the packages: `tour/` holds sample Go. |
| `tests/smoke-parts.sh` | That the four parts add up to the whole suite: every check runs in exactly one part. | `tests/smoke-parts.sh` |
| `tests/docs-drift.sh` | That the docs keep up with the code: every slash command named in `docs/claude-code.md`, every command in `wiki.sh`'s usage in `docs/using.md`, every relative link in `README.md`, `docs/*.md` and `tour/guide.md` finding its file and heading. The suite's "Docs keep up with the code" section tests it on a made-up tree. | `tests/docs-drift.sh`; CI's `lint` job runs it on every change |
| `tests/budget.sh` | The size budget: bytes of text an agent is handed (hook output, `wiki start`, the handbook, the skill description, the MCP instructions), compared with `tests/budget.tsv`. | `tests/budget.sh` |
| `tests/wiki-use-cases.tsv` | Command lines, each with whether it counts as a wiki lookup, upkeep or neither. It holds the three copies of that rule to one answer: two in `wiki.sh`'s Python and one in `internal/tokens`. A new spelling is added here. | The "Weekly report" section of `tests/smoke.sh`, and `go test ./internal/tokens/` |
| `tests/ui-lint.sh` | No colour code outside `ui.sh`, and no command printing without the kit. | `tests/ui-lint.sh` |
| `scripts/gallery.sh --check` | What each command a person reads prints, against the golden files in `tests/gallery/`. | `scripts/gallery.sh --check` |
| `tests/obsidian-plugin.test.js` | The Obsidian plugin, with stand-ins for Obsidian's API and the wiki command. | The smoke suite runs it when `node` is installed. |
| `tests/tty_run.py` | Not a test: runs a command at a real pseudo-terminal and types its answers, for checks that need a terminal. | Used by the suite. |
| `docs/agent-test.md` | Not automated. A script that an agent other than Claude Code (Codex, Cursor, Gemini, Copilot) follows step by step, marking each step PASS, PARTIAL or FAIL, and saves as a report in the `llm-wiki` wiki. It covers what an agent really does with the tool, which the smoke suite can't. | Ask the agent to follow the file. |

### How the smoke suite is organised

A table at the top of `tests/smoke.sh` gives each section a part number (1 to 4) and the earlier sections whose state it reads. Running one section also runs the sections it uses, without counting their checks. The whole suite takes many minutes, so the local habit is to run only the sections that cover a change and leave the rest to CI. Secret-scan checks are skipped unless gitleaks is installed.

The suite never uses the network or the machine's real services. `LLM_WIKI_*` variables point the code at stand-ins: `LLM_WIKI_HELPER_BASE` for the helper's download address, `LLM_WIKI_LAUNCHCTL`, `LLM_WIKI_SYSTEMCTL` and `LLM_WIKI_CRONTAB` for the schedule, and fake programs on the `PATH` for `gh`, `claude` and the like. A command that reaches a new outside program needs such a variable, or a fake, before it can be tested.

### CI

`.github/workflows/ci.yml` runs on every pull request and on pushes to `main`.

| Job | Runs on | Does |
| --- | --- | --- |
| `changes` | Linux | Decides whether the `go`, `helper` and smoke jobs run. `scripts/ci-changes.sh` says no only when every changed file is one nothing reads, such as the README, the roadmap and most guides in `docs/`. For a pull request whose new commit only merges `main` into the branch, where git's one conflict was `NEWS.md` and every entry was kept, `scripts/ci-news-merge.sh` says no too, once the checks on the branch's commit before it passed (read through the API, so this job's token can also read checks). When it can't tell what changed, they run. |
| `lint` | Linux | `shellcheck` on the shell scripts its step in `ci.yml` lists by name (a new script has to be added there, and a smoke test fails until it is), `tests/docs-drift.sh`, which fails when the docs fall behind the code (so a change to the guides alone, which skips the suite, is still checked), the suite's News section, which checks `NEWS.md`'s entries (so a commit that skips the suite still has them checked), a check that the smoke matrix lists every part, `scripts/release.sh lint` (the version in `plugin.json` is MAJOR.MINOR.PATCH and not below the newest release tag; it needn't change, and the job fetches the whole history for the tags), and `claude plugin validate .` with a pinned Claude Code version. Always runs. |
| `go` | Linux | `gofmt`, `go vet`, `go test` on the helper's packages, with the compiler `helper.lock` names. |
| `helper` | Linux | Builds every platform with the compiler `helper.lock` names and fails unless the bytes match the lock. It publishes nothing. |
| `release` | Linux | Once `lint`, `go`, `helper` and every smoke part have passed, publishes what `helper` built as the release `helper-<source hash>`, if it is not there yet. The one job whose token can write, and it checks out and runs none of the change's code. |
| `smoke part 1..4` | Linux and macOS | Eight jobs. macOS uses Apple's bash 3.2 and a terminal's locale. Both install a pinned gitleaks, the lock's Go compiler and Node 20. A check the suite skips is also a warning on the run. |
| `smoke (ubuntu-latest)`, `smoke (macos-latest)` | Linux | The two checks branch protection requires, standing for the whole workflow: they need every other job. Each passes when `changes` and `lint` passed, `go`, `helper` and every part passed or no suite was needed, and `release` passed or had nothing to do. A job that failed or was cancelled fails them. |

Every job's token can only read, except `release`'s, which can write, and `changes`'s, which can read checks too. Every job that uses Go installs the compiler `helper.lock` names, read from that one line. The `release` job publishes from the pull request, before the merge but only after every test has passed on its commit, as a prerelease, so the release is there by the time a merged `wiki.sh` names it. A pull request from a fork can't publish: push its branch to this repository and open the pull request from that, or run the workflow by hand on the branch. That job publishes the helper, at every merge as before; the release of llm-wiki itself is the next workflow's.

### The release workflow

`.github/workflows/release.yml` runs when a tag `v*` is pushed, and on nothing else. Its token may do nothing by default: each job names what it may do, and only `publish` may write.

| Job | Runs on | Does |
| --- | --- | --- |
| `check` | Linux | First, that the tag still names the commit the run was started for. Then `scripts/release.sh check --tag <tag>`, which refuses a shallow clone: the tag names the version in `plugin.json`, which is MAJOR.MINOR.PATCH, has no tag of its own yet and is above every release tag; the commit is on `main`'s own line, is the one that set the version, and no earlier commit of that line had the version (set, taken back, set again); `NEWS.md` has entries since the last release, which become the notes. The last release is the newest release tag below the version that `stable` holds, so a tag whose release failed isn't one. Then: the release isn't published yet, and `stable` can move to the tag without force. Validates the plugin as `ci.yml`'s lint does. Last, `scripts/release.sh tested --commit <sha>`, which says whether CI already tested the commit: `ci.yml` passed on it as a push to `main` of this repository, with `lint`, `go`, `helper`, `release` and exactly the smoke parts its matrix names passed (skipped is not passed), and the helper release its `helper.lock` names is published. Anything it can't show, a `gh` that fails included, is no. Its token can read Actions runs for this. Nothing else runs until it passes. |
| `go`, `helper`, `smoke part 1..4` | Linux, and macOS for the suite | Only when `check` couldn't show that CI tested the commit; skipped when it could, which, `main` being protected, is the usual case. As in `ci.yml`, on the tag's commit: the whole suite on both systems, and the helper built and compared with `helper.lock`. |
| `publish` | Linux | Once `check` passed and the other three all passed, or CI had tested the commit and all three were skipped; a failure or cancellation anywhere, and it doesn't run. With nothing checked out: that the tag, read from GitHub now and followed through an annotated tag to its commit, still names the commit that was tested; the helper release, published from `helper`'s build if CI on `main` hasn't made it yet, or, when CI tested the commit, read again to be sure it is there; the GitHub release `v<version>` with the notes, or, run again, a check of the one already published; and only then `stable`, matched as exactly `refs/heads/stable`, moved to the tag through the API with force off, so only forward. It can be re-run. |

## Release and distribution

A release is a tag `v<version>` on the commit of `main` that set the version in `.claude-plugin/plugin.json`, made on purpose and published by the release workflow, which then moves the branch `stable` to it. `main` may be ahead of the last release. `main` is protected: it takes a pull request with the required CI checks passing, for admins too.

Claude Code follows the ref a marketplace was added at: `owner/repo` follows `main`, `owner/repo@stable` follows `stable`, and `owner/repo@v1.2.0` stays on that release. It installs the plugin again only when the version in the manifest changes, and keeps the files it cached for a version it has seen. So:

- **Following `stable`**: a release reaches them when the workflow moves `stable`, after every test has passed on the tag's commit, in CI on `main` or in the release workflow. Moving `stable` back to an older release takes them back.
- **Following `main`** (everyone who installed before stable existed): a change reaches them only when the version on `main` changes, at the merge that changes it, before the release workflow runs. Commits after it under the same version reach nobody until the next version. That is why `scripts/release.sh` only lets the commit that set a version be released as it.

### How a change reaches a user

| The user installed | Gets new code by | Then |
| --- | --- | --- |
| The Claude Code plugin | Claude Code's plugin auto-update, or `wiki update`, which runs `claude plugin marketplace update` and `claude plugin update`, and says which version it left and reached, from Claude Code's install record (`plugins/installed_plugins.json` in `CLAUDE_CONFIG_DIR` or `~/.claude`). Either installs only a new version. | The next session's hook repoints the `wiki` command and fetches the matching helper in the background. |
| A clone of this repo | `wiki update`, which runs `git pull` in the clone, and says so when the version in its manifest changed. | `wiki update` downloads the helper. |

Either way `wiki update` then pulls every collection, upgrades each wiki's handbook to the template's, pushes, asks about new settings, and prints unseen news.

### What carries a version

| Thing | Version today | Where it is set | Bump it when |
| --- | --- | --- | --- |
| llm-wiki, a release | 1.0.2 | `"version"` in `.claude-plugin/plugin.json`, read by `llm_release` in `wiki.sh` and checked by `scripts/release.sh` | A release: MAJOR.MINOR.PATCH, for fixes, additions, and "read this first". Then tag the merge that set it `v<version>`. Never reuse one. |
| The handbook | 46 | Top of `template/AGENTS.md` | Any change to `template/AGENTS.md` or `template/rules/`. At most one a day. |
| The helper protocol | 28 | `cmd/llm-wiki/main.go` and `GO_PROTOCOL` in `wiki.sh` | A ported command's arguments or output change. |
| The helper release | `helper-<source hash>` | `helper.lock` | Any non-test change under `cmd/` or `internal/`, or to `scripts/helper.sh`. |
| The kit and conventions | 4 | `ui.sh` and `docs/conventions.md` | `ui.sh` changes. Copy it to llm-relay in the same sitting. |
| The extension API | 4 | `EXT_API` in `wiki.sh` | The contract between `wiki.sh` and an extension changes. |
| The Obsidian plugin | 0.1.0 | `obsidian-plugin/manifest.json` | The plugin changes. |

### The three change records

- **`CHANGELOG.md`** has one section per handbook version, written for the person upgrading, with `- Do:` lines for anything they must do. `wiki upgrade` prints the sections a wiki missed.
- **`NEWS.md`** has dated entries for changes a user would notice outside the handbook, at most four lines each. `wiki update` and `wiki news` print the ones a machine has not seen. `wiki status` says how many are new and points to `wiki news`.
- **`ROADMAP.md`** lists what is planned, what is still untested, and what was decided against. A finished item moves to Done.

### Handbook upgrades

A handbook change is rolled out per wiki, not per machine. `wiki upgrade` compares a wiki's handbook files with `handbook-hashes.tsv`, the record of what every version shipped. A file that matches what its version shipped is replaced. A file somebody edited is replaced too, after its text is copied beside it as `<file>.before-v<new version>`, and the upgrade names it. If that copy can't be made, nothing is replaced. With the plugin's auto-update on, the next session upgrades the wikis, commits the upgrade and says what changed.

## Where to look

Function names are given instead of line numbers, because `wiki.sh` moves every week.

| To change or understand | Look at | And remember |
| --- | --- | --- |
| What a command does | `cmd_<name>` in `wiki.sh`. The dispatcher is the last 300 lines or so of the file. | Add a smoke test. |
| Adding a command | `cmd_<name>`, a line in the dispatcher, its lines in `usage_text`, and its name in `COMMANDS`, all in `wiki.sh` | `COMMANDS` feeds tab completion and keeps an extension from taking the name. A command an agent reads also goes in the `style_off` list in the dispatcher, so it prints plain. One an agent runs that writes goes in `PERM_SUBCOMMANDS`, the allow rules setup offers. |
| How a command looks at a terminal | `ui.sh`, `docs/conventions.md` | Run `scripts/gallery.sh` and commit `tests/gallery/`. |
| The demos and diagrams the guides show | `scripts/demos/`, `docs/assets/` | Run `scripts/demos/build.sh --dry-run` after changing a command a tape types, and re-render with `vhs` when its output changes. |
| Keeping the docs in step with the code | `tests/docs-drift.sh`, run by CI's `lint` job, and its tests in the "Docs keep up with the code" section of `tests/smoke.sh` | A new slash command goes in `docs/claude-code.md`, and a new command in `docs/using.md`. A renamed heading breaks the links to it. |
| A command that has a Go port | The Bash in `wiki.sh` and its package in `internal/`, together | Same bytes from both. Raise the protocol in both places. Run `scripts/helper.sh lock`. |
| How `wiki.sh` finds and trusts a helper | In `wiki.sh`: `go_helper` (which one to use), `helper_ok` (the protocol check), `helper_fetch` (the download, kept only if its SHA-256 is the one in `helper.lock`), `helper_auto` (the background fetch at session start) | |
| A rule agents follow | `template/AGENTS.md`, `template/rules/` | Bump the version, add a `CHANGELOG.md` section, run `scripts/handbook-hashes.sh`. |
| What a session is told when it starts | `hooks/session-start.sh`, `cmd_start` in `wiki.sh` | Keep it short. `tests/budget.sh --update` records the new size. |
| What a user's message recalls | `cmd_prompt_hook` and `prompt_recall` in `wiki.sh`, `hooks/user-prompt.sh` | |
| Reminders, lookup logging, handoff logging | `hooks/reminders.py`, `session_reminders` in `wiki.sh` | |
| A hook that failed without a word | `hooks/hook-note.sh`, and `hooks.log` in the state folder | Every hook exits 0, so a session never breaks. A failure is one line in `hooks.log`, which keeps its last 200, and `wiki status` counts the week's. `hooks/reminders.py` writes the same line: change them together. |
| Hooks that stopped running | `last-run/` in the state folder, written by the three hooks and `claude_session_seen`; `hooks_quiet` in `wiki.sh` | Some apps run no plugin hooks. `wiki status` says so when the hooks haven't run for a day and a Claude Code session has run a wiki command since, or, where no hook has ever run, for a day since the first such command. |
| Which wiki covers a repository | `which_wiki` in `wiki.sh`, `internal/routing` | |
| Saving a note | `cmd_capture` and `capture_note` in `wiki.sh`, `internal/capture` | |
| The compile lock | `cmd_lock` and `lock_write` in `wiki.sh` | |
| Sync, merges and page clashes | `cmd_sync`, `pages_settle` in `wiki.sh`, `template/.gitattributes` | |
| The secret scan | `hooks/pre-commit`, `hooks/llm-wiki-gitleaks.toml` | |
| An MCP tool | `mcp/server.py` and `internal/mcp/tools.go`, together | Same replies from both, descriptions included. |
| A slash command | `commands/<name>.md` | `wiki.sh` also makes skills from these for Antigravity, Codex and Cursor. |
| The plugin's manifest or hooks | `.claude-plugin/`, `hooks/hooks.json` | `claude plugin validate .` |
| An extension | `extensions/wiki-<name>`, `docs/extensions.md` | Update the guide by hand when the contract changes. Smoke tests only check that it still contains a few fixed strings, such as `LLM_WIKI_EXTENSION` and `wiki-setup`. A change to the guide alone still runs the suite. |
| How extensions are run and scheduled | `run_extension`, `ext_run`, `cmd_extensions`, `cmd_schedule` in `wiki.sh` | |
| A journal setting | One line in `JOURNAL_SETTINGS` in `wiki.sh` | |
| Any other setup question | A step in `cmd_setup`, recorded with `setup_mark` | |
| A to-do line in `wiki status` | `todo_add` in `wiki.sh` | Every item ends with its fix: `Run:`, `Ask an agent:` or `Do:`. |
| The list of git variables that are cleared | Top of `wiki.sh`, `cmd/llm-wiki/main.go`, `mcp/server.py`, `hooks/session-start.sh`, `hooks/reminders.py`, `scripts/migrate-to-plugin.sh` | Six copies. A smoke test checks they agree. |
| A smoke test | Its `if section "<name>"` block in `tests/smoke.sh`, and its line in the table at the top | A new part also goes in the CI matrix. |
| What CI runs or skips | `.github/workflows/ci.yml`, `scripts/ci-changes.sh`, `scripts/ci-news-merge.sh` | A release reuses CI's run on `main`: `scripts/release.sh tested` names its jobs and reads its smoke matrix. A smoke test checks the names. |
| Cutting a release | `scripts/release.sh`, `.github/workflows/release.yml`, the "Releases" section of `tests/smoke.sh` | The workflow's smoke matrix and pinned Claude Code are `ci.yml`'s: a smoke test checks they agree. |
| The tour | `tour/guide.md`, `cmd_tour` in `wiki.sh` | It runs on the real handbook, so check it after a handbook change. |
