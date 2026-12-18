# Maintaining the template

For whoever changes the rules, the script or the plugin. Work in a clone.

## What's here

```
README.md          The landing page.
LICENSE            MIT.
docs/              The guides. For people: claude-code, other-agents, using, obsidian, teams,
                   extensions, troubleshooting. For maintainers: this page, architecture (the map of
                   the codebase), conventions (how commands look and speak), agent-test.
AGENTS.md          Tells an agent this is the template and how to start a wiki from it.
CLAUDE.md          Imports AGENTS.md for Claude Code.
ROADMAP.md         Planned improvements, untested areas, and what was decided against.
CHANGELOG.md       What each handbook version changed. upgrade prints the parts you missed.
NEWS.md            What's new outside the handbook. update and news print what this machine hasn't seen.
wiki.sh            Setup and upkeep. Run it with no arguments for the commands.
ui.sh              The kit: how every command looks at a terminal. llm-relay carries a copy. docs/conventions.md.
go.mod cmd/ internal/  The compiled helper, llm-wiki, which wiki.sh uses for ported commands when it has one. See below.
helper.lock        The released helper for this commit: its compiler, source hash and a SHA-256 per platform.
handbook-hashes.tsv  What each handbook version shipped, so upgrade can tell an edited file from an old one.
template/          The scaffold, copied whole to start a wiki.
  AGENTS.md        The core handbook. Loaded in every session.
  rules/           The rest of the handbook. Read on demand.
  CLAUDE.md        Imports the handbook for Claude Code.
  .gitattributes   Lets git merge index.md and log.md from two people without a conflict.
  .gitignore       Keeps the compile lock, Obsidian's settings and system files out of git.
  links.md         Shared wikis this one can fall back to.
  patterns.md      Recurring feedback, tallied toward a fix.
  open.md          What is waiting on someone or on a date.
  repos.md         Repositories this wiki covers, when more than one.
  raw/ wiki/ data/ Sources, compiled pages, structured data.
skills/llm-wiki/   The Claude skill that finds, runs, and scaffolds wikis.
.claude-plugin/    The plugin manifest, and the marketplace that lists it.
commands/          The plugin's slash commands. wiki.sh also makes skills from them for Antigravity, Codex and Cursor.
mcp/server.py      A local MCP server for sessions with no file access. wiki mcp starts it where there is no compiled helper; it runs wiki.sh.
extensions/        The extensions that ship with llm-wiki (jira, confluence, github, gitlab, jenkins) and their shared Python. docs/extensions.md.
obsidian-plugin/   The Obsidian plugin that wiki obsidian --plugin copies into a vault.
tour/              The guided tour: guide.md, the sample wikis, and a sample repository whose Go is not the helper's.
hooks/
  hooks.json       The plugin's hooks: session-start.sh, user-prompt.sh and pre-tool-use.sh.
  session-start.sh Finds the session's wiki, points the session at it, keeps the wiki command current, and writes the session's reminders.
  user-prompt.sh   At UserPromptSubmit, hands a session the pages and notes the user's message finds. wiki.sh does the search (`__recall --text`) and the once-a-session bookkeeping (`__prompt-hook`); Codex's `__codex-prompt` and Antigravity's `__agy-prompt` come through the same code.
  pre-tool-use.sh  Hands a session the wiki reminders that apply to a tool call. reminders.py does the matching.
  reminders.py     The matching for reminders, and the lookup and handoff logging.
  agy-hook.sh      Antigravity's tool-call hooks, the counterpart of pre-tool-use.sh.
  hook-note.sh     hook_note: the one line a failed hook leaves in hooks.log. Sourced, never run.
  pre-commit       The secret scan that wiki.sh installs in wiki repos.
  llm-wiki-gitleaks.toml  The scan's gitleaks rules, given by name so a file in the wikis can't replace them.
scripts/
  helper.sh        Builds the helper for release and writes helper.lock. CI checks it and publishes.
  gallery.sh       Renders every command a person reads into tests/gallery/. --check compares.
  handbook-hashes.sh  Keeps handbook-hashes.tsv. Run it as part of every handbook change.
  ci-changes.sh    Says whether a change needs the test suite. CI's changes job runs it.
  ci-news-merge.sh  Says whether a pull request's new commit only resolves NEWS.md against main, so the suite can be skipped. The changes job runs it after ci-changes.sh.
  migrate-to-plugin.sh  Moves a machine from the clone-and-line setup to the plugin.
  microsoft_copilot_setup.py  wiki setup microsoft-copilot: a read-only GitHub App and a Microsoft 365 Copilot agent. Pins Microsoft's toolkit version.
tests/
  smoke.sh         The smoke suite: wiki.sh, the hooks, the secret scan, the extensions, the MCP servers, the helper's parity. CI runs it in four parts.
  smoke-parts.sh   Checks that the four parts add up to the whole suite.
  budget.sh, budget.tsv  The size budget: bytes of text an agent is handed, against the recorded sizes.
  ui-lint.sh       Fails on a colour code outside ui.sh, or a command printing without the kit.
  docs-drift.sh    Fails when a command ships with no guide naming it, or a link in the guides finds no file or heading. CI's lint job runs it.
  gallery/         What each command a person reads prints, kept by scripts/gallery.sh.
  obsidian-plugin.test.js  The Obsidian plugin, with stand-ins for Obsidian. The suite runs it when node is installed.
  tty_run.py       Runs a command at a real pseudo-terminal and types its answers, for the suite.
  wiki-use-cases.tsv  Command lines and whether each counts as a wiki lookup, upkeep or neither.
.github/workflows/ci.yml  CI: lint (shellcheck, the docs check, the News section, plugin validation), the Go checks, the helper build and release, and the smoke parts on Linux and macOS.
```

## The compiled helper

`wiki.sh` is being ported to Go one command at a time. The Go lives in `cmd/llm-wiki` and `internal/`, uses the standard library only, and builds to `bin/llm-wiki`, which git ignores:

```
go build -o bin/llm-wiki ./cmd/llm-wiki
```

Nobody needs it. `wiki.sh` uses one when it finds one that prints the protocol number `wiki.sh` expects, and otherwise runs the Bash and Python it always has. Plugin users and clones get the released build without building anything: `wiki update` and session start fetch it (see Releasing the helper, below). So for now every ported command exists twice, and the rules are:

- **Same output.** A port prints what the old code prints, byte for byte. `tests/smoke.sh` runs both and compares them when `go` is installed. Change both together.
- **New features wait.** A port changes nothing a user can see. Add to a command after its port has landed, not in it.
- **The protocol.** When a ported command's arguments or output change, raise `protocol` in `cmd/llm-wiki/main.go` and `GO_PROTOCOL` in `wiki.sh` together. A binary built from an older checkout is then passed over, not trusted.
- **Fail quietly.** The helper prints a command's output only once it has all of it, so a failure leaves nothing behind and `wiki.sh` falls back.
- **Checks.** `gofmt -l cmd internal`, `go vet ./cmd/... ./internal/...` and `go test ./cmd/... ./internal/...`. Name the packages: `tour/` holds Go too, as sample code for the tour.

`LLM_WIKI_NO_GO=1` makes `wiki.sh` ignore the helper, and `LLM_WIKI_GO=<path>` points it at another build, in a command you type: it says so on stderr at a terminal or in an agent's shell. The hooks ignore `LLM_WIKI_GO`, `LLM_WIKI_HELPER_DIR` and `LLM_WIKI_EXTENSIONS_DIR` (see "How wiki.sh picks a helper" in `docs/architecture.md`), so a test of a hook gets its helper from `bin/llm-wiki` or a fetched release in a copy of the checkout, and its extensions from the usual folder under a home of its own.

Both start the same way, `wiki.sh` at its top and the helper in `main` (`gitSafe`, `gitClean`): every git they start gets `safe.bareRepository=explicit`, and none sees `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE` or the other variables that name a repository. A dotfiles setup exports some, git exports some to its hooks, and git answers for the repository they name before it looks at the folder. The list is also in `mcp/server.py`, `hooks/session-start.sh`, `hooks/reminders.py` and `scripts/migrate-to-plugin.sh`, and a smoke test checks they agree. Code that needs one, as the history store and `links_take_out` do, sets it on that one command. The promise is narrow: nothing in the environment makes the tool act on a repository or work tree other than the one a folder belongs to. A caller who can set what runs a program (`GIT_SSH_COMMAND`, `GIT_EXEC_PATH`, `core.hooksPath` and the like) can run programs anyway, and that is not guarded against. `GIT_CONFIG_COUNT` entries are kept: git reads `core.worktree` and `core.bare` only from a repository's own config, so none of them can redirect it.

### Releasing the helper

People who don't build the helper get it from a GitHub release. `wiki update` and `wiki helper fetch` download the one for their platform and keep it only if its SHA-256 is the one in `helper.lock`, which came with the code they already run. So a download is trusted no further than the code is, and no binary lives in git.

That depends on the build being reproducible: the same source, compiler and flags give the same bytes on any machine. `scripts/helper.sh` builds that way, with the compiler `helper.lock` names.

- **After changing anything under `cmd/` or `internal/`** (tests aside), **or `scripts/helper.sh` itself**, run `scripts/helper.sh lock` and commit `helper.lock`. The script is part of the source hash, since it holds the build flags. A smoke test fails when the lock is behind the source.
- **CI's `helper` job** builds every platform on Linux and fails unless the result is what the lock says. Its `release` job then publishes that build as the release `helper-<source hash>`, once lint, the Go tests and every smoke part have passed. It does this on the pull request, so the release exists before the merge.
- **To move to a newer compiler,** change the `toolchain` line in `helper.lock` and run `scripts/helper.sh lock`.
- **A pull request from a fork** can't publish. Push its branch to this repository and open a pull request from that, or run CI on the branch by hand (Actions, CI, "Run workflow"), to release it.

Session start fetches too, in the background, when the release a checkout names isn't on the machine: the Claude Code hook and `wiki start` both call `helper_auto`. It is quiet, tries once in six hours, and `wiki helper auto off` turns it off. `wiki setup` asks about it once.

`wiki helper` says which helper a checkout is using. `wiki.sh` looks for one built in the checkout, then the release its lock names while its bytes match the lock, then the newest older release on the machine that speaks the same protocol and was checked when it was downloaded and hasn't changed since. A folder there that `wiki.sh` didn't fetch is never run. "How wiki.sh picks a helper" in [the codebase map](architecture.md) has how a download is checked once and trusted after. Downloads go under `~/.local/share/llm-wiki/helper/`, outside the plugin's folder, so a plugin update doesn't remove them. Old ones aren't cleaned up yet.

Ported so far: both token tables in `wiki report` (`report_tokens` and `report_tokens_gemini`; the rule that files a call that touches the wikis as a lookup or upkeep, `wiki_kind` in each Python and `classify` in `internal/tokens/class.go`, lives in all three copies, so change them together), the body of `wiki standup` (`standup_activity`, in `internal/standup`), the Python of `wiki journal backfill`, `wiki which`, `wiki find`, the MCP server, the table of `wiki status`, `wiki capture`, and `wiki feedback add`. Each has its paragraphs below. The Gemini table's Python stops at the first step it can't read, so its port doesn't copy each way of failing. It returns an error on anything it isn't sure of, and the Python decides. `cmd_standup` keeps the options, the dates and `--save`, runs under `LC_ALL=C` so order and matching don't depend on the locale, and passes its repositories and comma lists in final form. Anything that port isn't sure of, such as a pattern with a bracket or a file grep would call binary, is an error, and the Bash answers. The digest of `wiki journal backfill` (`journal-backfill`, in `internal/backfill`) is written to a temporary file and renamed into place, so a failed run leaves an old digest as it was. `journal_backfill` keeps the options, the dates and `--done`. Like the Gemini table, it returns an error on any record the Python might read differently or stop at, such as a line that is JSON but not an object, bad UTF-8 or a lone surrogate, and the Python answers. `internal/pyjson` holds the Python behaviours a port has to copy, such as the length of `json.dumps`, and `internal/pyos` the ones from `os.path`, `pathlib`, `fnmatch` and `datetime`, with the git lookups that name a folder's project.

`wiki which` is ported too (`which`, in `internal/routing`), for a name or, with none, for the repository the command runs in. Routing is more than that command: `wiki.sh` still chooses the collection, which every command does before it starts, and `which_wiki` stays for `start`, `sync`, `new` and `cover`. Both of the helper's answers leave by stdout, under a first line that says which one follows, `covered` or `uncovered`: the advice for a repository no wiki covers belongs on stderr with exit 1, and from a helper that would look like a failure. The port returns an error on a folder or file it can't read, on two wikis that list one repository, and on a name with a backslash or a line break, and the Bash answers. `which_miss` runs its `tr`, `grep` and `sort` under `LC_ALL=C`, so its close matches don't depend on the locale.

`wiki find` is ported too (`find`, in `internal/find`). `cmd_find` asks the helper, prints what it answers, and logs the search to `stats.csv` itself, so a search is logged once and the same way whichever answers: the helper's first line says how it went, `found <wiki>` with the first wiki that had a result, or `none`. The Bash it falls back to is `find_search`, which runs its `grep`, `awk`, `sed`, `cut` and `sort` under `LC_ALL=C`, with `local LC_ALL=C` for the order of the wikis. So everything is by byte in both: only the letters of ASCII match whatever their case, a page's line is cut at 120 bytes, and a file that isn't UTF-8 is read like any other. A cut at a byte can end inside a UTF-8 character, and the MCP server, which reads `find` through Python as text, fails on that. So both then drop the start of a character from the end of the line: `FIND_CUT` in `wiki.sh`, a `sed` that goes by byte, and `whole` in the Go. It is the same rule for text that isn't UTF-8, where a Latin-1 letter at the end of a line reads as such a start and goes too. `mcp/server.py` reads what `wiki.sh` prints with `errors="replace"`, so bytes that aren't UTF-8 come back as U+FFFD and never end a call. The log line is written outside that function, by `stats_log`, which goes by byte too since the MCP server's port: see below. The port returns an error, and the Bash answers, on a folder or file it can't read, a word with a backslash (awk's `-v` reads it as an escape) or a line break, a file with a NUL byte, a link under `wiki/` (GNU grep follows one named on its command line and BSD grep doesn't), and a wiki or page whose name has a backslash or a line break. The wikis come in the order of the shell's `"$WIKIS_DIR"/*/` under `LC_ALL=C`, which sorts the names with the slash each match ends in, so `covers-nl` comes before `covers` and `llm-wiki` before `llm`; `routing.Folders` gives that order to `find`, `which` and `status`, and it decides which wiki a search is logged against. The helper stops reading pages once it has five to show, which changes nothing: the Bash takes a line from no page after its fifth. The Python MCP server's `wiki_search` runs `wiki find`, so it gets the port with no change of its own.

The MCP server is ported too (`mcp`, in `internal/mcp`), and it is the one command that stays up, so two of the rules above read differently for it.

- **It can't fall back partway.** `cmd_mcp` chooses once, when the server starts: the helper when `go_helper` finds one, `mcp/server.py` otherwise. After that the helper's server must answer every line, whatever it holds, and nothing but replies may reach its stdout. A panic inside a tool is a `-32603` reply, with the trace on stderr.
- **Same output means the same replies.** For the same lines in, both servers give the same replies, compared as JSON, and leave the same files: `stats.csv`, the tips file, the notes. The bytes differ: Go writes no space after a colon or a comma, sorts an object's keys, and writes text as UTF-8 where Python writes `\u` escapes. The smoke test feeds both the same batches of requests, in the Collections section, and runs every check of the MCP section against each. Change both servers together, the tools' descriptions and the instructions included.

It answers from the helper's own packages what they can answer. `wiki_search` goes through `internal/find`, and the server then writes what `wiki.sh find` writes besides its output, each once: the line in `stats.csv`, as `stats_log` does, and `used:find` in the tips file, as `record_use` does. For two writers to log the same word, `stats_log` had to stop using `cut -c` in the user's locale: BSD `cut` counts characters there and GNU `cut` counts bytes whatever the locale, so the line differed between macOS and Linux. It now cuts at 60 bytes under `LC_ALL=C` and drops a character the cut left unfinished, with `FIND_CUT`, and the Go does the same with `find.Whole`. `wiki.sh` passes the tips file's path in `LLM_WIKI_TIPS`. Which collection covers a repository, for `wiki_start`, goes through `internal/routing`. Where either returns an error, the server runs `wiki.sh find` or `wiki.sh which`, which do all of it, as the Python always does. `wiki_list` and `wiki_read` never ran `wiki.sh`. The tools over commands that aren't ported run `wiki.sh` as the Python does: `start`, `status`, `capture`, `sync` and `feedback add`, with the server's environment plus `WIKIS_DIR` and `LLM_WIKI_CMD`, in the temp folder, with stdin that ends at once unless there is a note, and 90 seconds for the run and its output together. When the time is up `wiki.sh` is killed and what it started is left, as `subprocess.run` leaves it.

Three things Python does that the port has to copy, because a reply shows them:

- **Python gives its children a UTF-8 locale.** In the C locale, which is what the desktop app starts a server in, Python sets `LC_CTYPE=C.UTF-8` for itself and so for every `wiki.sh` it runs, whose `cut`, `tr` and `awk` then go by character. Go sets nothing. So `mcp_ctype` in `wiki.sh` works out what Python would set, and `cmd_mcp` exports it before it starts the helper. Without it the two servers' `wiki.sh` cut text at different places.
- **Text mode.** Python reads what `wiki.sh` prints, and a page, as text: a run of bytes that isn't a character becomes one U+FFFD, where Go's own conversion gives one for each byte, and `\r\n` and `\r` become `\n`. `str.strip` and `splitlines` know a few more characters than Go's. These are in `internal/mcp/text.go`, with test values printed by Python.
- **`x or default`.** `server.py` reads every argument that way, so `null`, `""`, `0` and an empty list all mean the default. Python's `$` also matches before a line feed at the end of a name, so one is let through to `wiki.sh`, which refuses it in both.

Where the helper's server differs, on purpose. Python reads a line that isn't UTF-8 in the C locale and stops with a traceback in a UTF-8 one: to the helper's it is a parse error anywhere, and so are `NaN` and `Infinity`, which Python reads and writes back. An argument of the wrong type is `-32603` in both, with Python's exception text in one and the argument's name in the other, except a `collection` of the wrong type, which Python answers as a collection it doesn't have. A `\ud800` escape reaches the helper's as U+FFFD and Python stops the call at it. A NUL byte in a path is the tool's own `no file` error, where Python stops the call. `mcp/server.py` reads `repos.md` with `errors="replace"` since this port, so `wiki_list` no longer stops at one that isn't UTF-8.

Still Python at setup, not in the server: `chat_state`, `chat_write` and `mcp --print`. So `wiki setup chat` needs `python3` even where the server no longer does.

The table of `wiki status` is ported (`status`, in `internal/status`): a row for each wiki, the to-do lines the rows give, and the notes waiting in each other collection, for the `also:` lines. That is the half of the run that grows with the number of wikis. Everything after the table stays in `cmd_status`: the journal, delegation, plugin, secret scan, feedback, news, tips and setup lines read the machine's setup and lists that only `wiki.sh` holds, and porting them would mean writing every new setup step and tip twice. The helper's answer leaves by stdout: a first line `status`, then one line for each thing, tagged `row`, `todo`, `ahead` (a wiki ahead of the plugin's template, which a to-do further down needs) or `also <count>`, one for each `--also` folder, in order. `status_helper` takes it only whole: a line it can't place, no first line, a count missing or a failure, and it prints nothing and `status_table`, the Bash, makes the table. `status_table` and `status_waiting` run under `LC_ALL=C`, and export it: a `local` is exported only if `LC_ALL` already was, and a terminal sets `LANG` and leaves `LC_ALL` unset, so without the export the commands they run kept the terminal's locale. Before, the order of the wikis followed the locale, and in a UTF-8 one macOS's `sed` and `tr` stopped at a byte that isn't UTF-8, which ended `status` partway with no message. The shell's glob sorts its matches with the slash each ends in, so `covers-nl` comes before `covers`, and the helper sorts so too. The helper returns an error, and the Bash answers, on anything it can't read (which the Bash shows as `?`), a NUL byte, a link under a wiki's `wiki/`, a name with a line break, the name of a wiki behind the template with a space or a glob character in it, a wiki with no `log.md` (the Bash counts no ingests for it), a version too long for the shell's test, and two dates in `patterns.md` that an awk might compare as numbers. `patterns_ledger`'s awk is copied with its quirks: an entry under a heading with no name gives what it gathered to the entry after it, and a status line is read again as a sighting once `- status:` is cut from it. The MCP servers' `wiki_status` still runs `wiki.sh status`, and gets the port that way.

`wiki capture` is ported whole (`capture`, in `internal/capture`), the first port that writes. `cmd_capture` hands the helper its arguments after `--`, with `$HOME`, `$PWD` and `--tty` when stdin is a terminal, and the Bash it falls back to is `capture_note`. The note is on stdin, and stdin can be read once, so a refusal can't be a failure: the helper's first line says which answer follows, `captured` and the line to print, or `refused` and what `cmd_capture` dies with. The helper returns an error, and the Bash answers, only before it reads stdin or writes: on an argument with a line break, which `sed` and `$( )` treat their own way, and on a `--file` it can't read, where the Bash stops at its `cat` with `cat`'s words. The slug is made under `LC_ALL=C` in both: ASCII letters lowered, and each run of other bytes one dash. A note's permissions are copied with the rest: the Bash copies a temporary file, so a note that came with its `Captured:` line is `0600`, from `mktemp`, and one that got the line here takes the umask's. The helper's MCP server saves a note through the package and runs no `wiki.sh` for it; where the package returns an error it runs `wiki.sh capture`. `mcp/server.py` runs `wiki.sh capture` as before.

`wiki feedback add` is ported the same way (`feedback-add`, in `internal/feedback`): `feedback_add` asks the helper, whose first line is `said` or `refused`, and the Bash it falls back to is `feedback_note`. The rest of `wiki feedback` (list, show, send, dismiss) stays Bash. `wiki.sh` passes what only it knows: the notes' folder, the mode file, the kinds, and the three lines a note carries about the machine, the commit, the handbook version and `feedback_system`'s line with the bash and git here. The details are on stdin, so the helper looks at everything that could send it to the Bash before it reads them: an argument with a line break, a `--file` it can't read, a folder of notes it can't write in, a note it can't read, and a note with the same summary whose `Seen:` count the shell would read its own way or whose last line doesn't end, where BSD and GNU `sed` differ. `feedback_note` runs under `LC_ALL=C`, exported as `status_table` does: the order of the notes, which letters match whatever their case, and the slug are by byte in both, and its `mkdir` is quiet, so a folder that can't be made is one refusal from both. One difference on purpose: the Bash drops a NUL byte from details on stdin, and bash 4.4 and later say so on stderr. The helper drops it and says nothing. The helper's MCP server keeps a note through the package with what `cmd_mcp` passes in `LLM_WIKI_FEEDBACK_*`, read once when the server starts, so a commit made while it runs isn't in the note's `llm-wiki:` line. There a NUL byte in the details goes to `wiki.sh`, since the server shows stderr.

## Change how a command looks

Read `docs/conventions.md` first. A command prints through the pieces in `ui.sh`, never a colour code: `tests/ui-lint.sh` lists what still doesn't. After the change, run `scripts/gallery.sh`, look at what changed in `tests/gallery/`, and commit it: the smoke test fails while the gallery is behind.

A change to `ui.sh` itself raises the kit's version in its second line and in `docs/conventions.md`, puts its new sha256 there, and is copied byte for byte to llm-relay, with the guide, in the same sitting. The smoke test prints the sha256 it expects.

## Change the rules

The handbook is `template/AGENTS.md` plus `template/rules/`. `AGENTS.md` loads in every session, so it holds only what every session needs. The rules files are read on demand: compile, conflicts, dependencies, delegation, extensions, feedback, journal, lint, open, patterns, peers, sync and workflows.

1. Edit them.
2. Bump the version at the top of `template/AGENTS.md`.
3. Run `scripts/handbook-hashes.sh`, which adds the new version's files to `handbook-hashes.tsv`. `upgrade` reads it to tell a wiki's handbook file as it shipped from one somebody edited, and keeps the edited text beside the new file. A second change in the same pull request, before the version is released, uses `--replace`. A smoke test fails while the record is behind the template.
4. Add a section for that version to `CHANGELOG.md`, written for the person upgrading: what changed, and `- Do:` lines for anything they need to do. `wiki upgrade` prints it.
5. Run `wiki upgrade --all` to roll it out to your own wikis.

The tour in `tour/guide.md` runs on the real handbook, and holds some of its steps back for later chapters. When a handbook change moves a step the tour shows, such as when to compile or propose a pattern, check the guide still fits. `tests/smoke.sh` checks that the sandbox has what the guide promises, not what an agent does with it.

Batch handbook changes: at most one version a day. Each version makes every machine's next session upgrade and commit. Seven versions in one day left people seeing "behind template" over and over.

## Add a setting

A journal setting is one line in `JOURNAL_SETTINGS` in `wiki.sh`: key, type, basic or advanced, default, description. That line writes the config entry, validates `journal set`, and makes `wiki setup --new` ask about it on every machine. Anything else a person configures needs its own step in `cmd_setup`, recorded with `setup_mark`.

## Release

A release is a version number, a `v<version>` tag on `main`, and the `stable` branch moved to it. The number is `version` in `.claude-plugin/plugin.json`. Claude Code updates an installed plugin only when that number changes, so a merge to `main` that leaves it alone reaches nobody who already has the plugin, and a merge that changes it reaches everyone who follows `main`, tagged or not. So change the number only in the pull request you mean to release, and tag its merge.

To release:

1. In a pull request, raise `version` in `.claude-plugin/plugin.json`, above every `v*` tag there is. The last pull request of the work being released can carry it, so the number needs no pull request of its own. A number is never used twice, even one whose release failed. `NEWS.md` needs at least one entry since the last release: they become the release's notes.
2. When it is merged, run `scripts/release.sh check` on `main`. It says what a release of that commit would be refused for, and prints the notes.
3. Tag that merge `v<version>` and push the tag. `.github/workflows/release.yml` does the rest: the same check, then whether CI already tested the commit as a push to `main` (`scripts/release.sh tested`). If it did, with every job passed and the helper release published, which `main`'s protection makes the usual case, the release doesn't test it again. Otherwise it runs the Go tests, the helper build and the whole suite on Linux and macOS. Then one job with write access confirms the tag still names the commit that was tested, publishes the release, and moves `stable` forward to it, never by force.
4. If the last job fails after the release is published, re-run that failed job, not the whole workflow: the first job refuses a release that already exists.

A tag whose release failed stays a used number: fix `main`, raise the number, and tag again. A tag made by mistake can be deleted, and `scripts/release.sh lint` names it when it is above the manifest. The script needs the whole history, and refuses a shallow clone.

The workflow's checks hold only against people who can't push a `v*` tag or push to `stable` themselves, because a tag runs the workflow file of the commit it names. Rulesets in the repository's settings are what limit that.

Every change, released or not, goes the same way:

1. Work on a branch.
2. Run the sections of the smoke tests that cover what you changed: `tests/smoke.sh --section "<name>"`, once for each, and `tests/smoke.sh --list` names them. They run in a temp folder with their own `HOME`, and never touch your wikis. Install gitleaks first, or the secret-scan tests are skipped. The whole suite, `tests/smoke.sh` with no option, is CI's job: it takes many minutes on one machine, and a change that breaks a section you didn't run shows there, on the pull request.
3. Push the branch and open a pull request. CI's `lint` job runs shellcheck on the scripts it lists by name (a new script goes on that list, and a smoke test fails until it is), `tests/docs-drift.sh`, `scripts/release.sh lint` (the version is well formed and not below a release), the suite's News section (which checks `NEWS.md`'s entries), a check that the smoke matrix names every part, and `claude plugin validate .` with a pinned Claude Code. Then the `go` job runs `gofmt`, `go vet` and `go test`, the `helper` job builds every platform and compares it with `helper.lock`, and the smoke tests run on Linux and on macOS with Apple's bash 3.2, in four parts at once on each. When every one has passed, the `release` job publishes the helper if this commit names a new one. A change only to files nothing reads, such as the README, the roadmap and most guides in `docs/`, skips the `go`, `helper`, smoke and `release` jobs: `scripts/ci-changes.sh` has the list. So does a pull request's new commit that only merges `main` into the branch, where git's one conflict was `NEWS.md` and every entry was kept, once the checks on the branch's commit before it have passed: `scripts/ci-news-merge.sh` decides, and anything it can't tell runs the suite. A merge with no conflict runs it too.
4. Merge when CI is green. GitHub enforces this: `main` is protected, so it takes a pull request with the required checks passing, for admins too. The required checks are `smoke (ubuntu-latest)` and `smoke (macos-latest)`, and each stands for the whole workflow: it fails when any job that had to run didn't pass. In an emergency, untick "Do not allow bypassing the above settings" in the repository's Settings → Branches, and tick it again afterwards.

Add a smoke test when you fix a bug or add a command. Each one is a line or two: see the helpers at the top of `tests/smoke.sh`.

The lints CI doesn't run as jobs of their own run inside the suite: `tests/ui-lint.sh`, `scripts/gallery.sh --check`, `scripts/handbook-hashes.sh --check` and `tests/budget.sh`. Run the first yourself before a commit that touches what a command prints. It's quick.

Code whose result can depend on the locale gets tested in three forms, because faults have hidden in each: the C locale (`LC_ALL=C`), a UTF-8 locale set the way a terminal sets it (`LANG=en_US.UTF-8`, with `LC_ALL` and `LC_CTYPE` unset), and a UTF-8 locale set with `LC_ALL`. CI's macOS jobs run the suite in the second, and Linux in its runner's own. A function's `local LC_ALL=C` reaches the commands it runs only when `LC_ALL` was already exported, so a function that needs it for its commands exports it.

A test of something that needs a terminal runs the command at a real pseudo-terminal, through `tests/tty_run.py` (`tty_run` in the suite, `"$TTYRUN"` after `env` or in a `bash -c`). Its standard input is the answers, typed one line at a time as the command asks: give `</dev/null` for none. Nothing in the code stands in for a terminal, because anything that can set a variable, a session included, could set it too (code review M5). A smoke check fails if such a switch comes back.

### The smoke test's parts

On macOS the whole suite took nine minutes in CI, so CI runs it in four parts, each its own job: `tests/smoke.sh --part <n>`. `tests/smoke.sh` with no option still runs everything, in order. `tests/smoke.sh --list` shows which part each section is in. `tests/smoke.sh --section "<name>"` runs one section and, without counting their checks, the earlier sections it uses.

The table at the top of `tests/smoke.sh` holds, for each section, its part and the earlier sections it uses: the ones that made a wiki, a repository, a file or a setting it reads. A part runs its own sections and, without counting their checks, the sections they use from other parts, in the suite's order. So a part starts from the state its sections expect, without copying setup into them.

To add a section:

1. Write it as `if section "<name>"; then` ... `fi`, like the others. The function a check needs from another section belongs with the helpers at the top, not in the section that first used it.
2. Add a line to the table: its part, its name, and the earlier sections whose state it reads. A section missing from the table fails the run.
3. Put it in the part that is quickest now. `SMOKE_TIMES=1 tests/smoke.sh --part <n>` prints how long each section takes. CI prints the same, so the macOS job logs give the real times. The slowest section by far is the GitHub extension, at about five minutes on a Mac: more than an even share, so it has a part nearly to itself. The next, the weekly report, the size budget and the collections, take a minute to a minute and a half each.
4. Run `tests/smoke-parts.sh`. It runs the whole suite and every part, and fails unless each check of the whole run is made in exactly one part, and every check passes. A check that passes in its part only because state is missing, such as a `lacks` with nothing there to find, is the risk it can't see. When a section reads what another made, name that section in the table.

To add a part, add its number to the `smoke` matrix in `.github/workflows/ci.yml`. The lint job fails when the matrix and the table don't list the same parts. Branch protection requires `smoke (ubuntu-latest)` and `smoke (macos-latest)`, which pass when every part has, so the required checks stay the same.

A change people will notice belongs in the setup guides or [Using it](using.md), not only in the CHANGELOG, and gets an entry at the top of `NEWS.md`: one line for each thing a user would notice, as the top of that file says. A new entry reaches plugin users through `wiki status`, even if they never run `wiki update`.

To try a change before pushing it, install the plugin from your clone: `claude plugin marketplace add <path to clone>`, then `claude plugin install llm-wiki@llm-wiki`. A marketplace added from a local path runs straight from your working tree, so a new session picks up your edits. Switch back with `claude plugin marketplace remove llm-wiki` and the install steps in [Set up with Claude Code](claude-code.md).

Every call to action that `wiki status` or `wiki report` prints ends with its fix: `Run:` a terminal command, `Ask an agent:` the exact request, or `Do:` a manual step. Add new flags to status's To do list with `todo_add`. A smoke test fails any item without a fix.

Keep the session hook's output short. Claude Code shows the model only a short preview of a long hook output and saves the rest to a file, which the model may never read. The hook points at the handbook rather than embedding it for this reason.

A collection that is its own git repository gets `core.symlinks=false` in its own config (`links_off`, wherever a collection is chosen or pulled), because git carries links and one pushed to a shared collection points wherever its text says on every machine that pulls it: a note in `raw/` could be any file there (code review M24). A local `true` is left alone, for someone who keeps links on purpose.

`ROADMAP.md` lists what's planned and what's still untested. When you finish an item, move it to Done and say what changed.
