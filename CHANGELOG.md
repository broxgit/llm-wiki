# Changelog

What changed in each handbook version, written for the person upgrading. `./wiki.sh upgrade` prints the entries newer than the version it upgraded from.

Format: one `## vN (date)` section per version. Lines starting `- ` say what changed. Lines starting `- Do:` say what to do about it. Newest first. Bumping the handbook version means adding a section here.

## v49 (2026-12-17)

Delegation survives a compaction, and the kinds of work the user's table lists are handed off whatever their size.

- `AGENTS.md` says to read a rules file again after a compaction when the work still calls for it. It used to say at most once per session, so a session that was compacted kept working without rules it had read and lost.
- `rules/delegation.md`: a kind of work the user's table lists goes to that row's model by default, whatever its size, as the mode says. The "big" test now decides only work the table doesn't list. The work must still be self-contained and checkable, and you still check it and log it.
- `rules/delegation.md` says to read `delegation.md` again after a compaction, before the next piece of work of a kind it lists, and that a `started` row from before yesterday counts as unrecorded. `wiki start` now prints the mode, the kinds the table lists and the Auto list.
- Do: run `wiki upgrade --all`.
- Do: run `wiki setup`, and say yes when it offers the new wiki line for `~/.claude/CLAUDE.md` and the other agents' instruction files. The new line says to run `wiki start` again after a compaction, hook or no hook.

## v48 (2026-12-14)

With background compile on, session start says when a wiki is due for lint, and a renew of the compile lock from another folder needs the token.

- `AGENTS.md` and `rules/lint.md` name a second trigger for lint: session start saying it is due. It says so only with background compile on, where no session ends a compile and so nothing else would check.
- `rules/compile.md` says `wiki.sh lock <wiki> --renew` works from the folder that took the lock, and from another folder takes your token: `--renew <token>`.
- Do: nothing. A session that renewed from another folder without the token is now refused, with who holds the lock and what to run.

## v47 (2026-12-02)

`rules/compile.md` says what a compile with nobody watching may do, and what a session tells the user about one.

- A new part, "With nobody watching", is for the agent `wiki compile` starts: it writes only `wiki/`, `data/`, `index.md`, `log.md`, `open.md` and `patterns.md` in its own wiki, sends anything for another wiki there as a note, never writes `wiki/conventions.md`, and leaves a note asking for a change there waiting for a session with a person.
- It says a change to anything else gets the run held, and that a session tells the user about a held run and the command they clear it with, `wiki compile <wiki> --clear` in a terminal, which an agent's shell is refused.
- Do: run `wiki upgrade --all`.

## v46 (2026-11-25)

A session frees the compile lock with the command that took it printed.

- `wiki lock <wiki>` prints the full command to free the lock, with its token: `wiki lock <wiki> --release <token>`. `rules/compile.md` says to free it with that command.
- `--release` refuses a lock another session holds, and leaves it as it was. With no token it still frees a lock taken from the same folder, so a session following v45 keeps working. `wiki unlock` still frees any lock.
- `rules/compile.md` says to free a lock by hand only while its first line still has your token.
- Do: run `wiki upgrade --all`.

## v45 (2026-11-20)

A session's `--file` and `--copy` take a file of the project or the wikis.

- `AGENTS.md` says that from a session, the file given to `wiki capture --file` or `--copy` must be in the repository the command runs in or in a wikis folder. `wiki capture` refuses any other with no terminal, so a note written to `/tmp` and passed with `--file` is refused. Piping the note in works from anywhere.
- At a terminal, any file is taken, as before.
- Do: run `wiki upgrade --all`.

## v44 (2026-11-20)

Compile writes `open.md` and `patterns.md` with commands, not by hand.

- `rules/compile.md`, `rules/open.md` and `rules/patterns.md` tell the agent to use `wiki open add`, `wiki open done` and `wiki patterns seen`. Each writes the entry in the ledger's own form, in one step, and refuses text that would break it. `open done` changes nothing when its text matches no open entry or more than one, and says which.
- `wiki capture` warns when a note's `Waiting:`, `Due:` or `Feedback:` line isn't in the form the handbook gives. The note is still saved. `rules/open.md` and `rules/patterns.md` say to fix it before it is compiled.
- The steps by hand stay, for an agent without the script.
- Do: run `wiki upgrade --all`.

## v43 (2026-11-19)

A reminder stops the command it names, not a command that mentions it.

- A `bash` reminder is now matched against the commands a call runs. Text in a heredoc, a comment, or a quoted string of several words no longer counts, so a note or a commit message that says "git push" doesn't set off a reminder about pushing. Each word of a pattern has to begin a word of the command: `git*commit` no longer fits `git merge --no-commit`. A `*` stays inside one command.
- A reminder given once stays given until a compaction or a `/clear`. It used to come back whenever the session-start hook ran again, which in some apps is often.
- `rules/compile.md` says how a `bash` pattern is matched.
- Do: if one of your `## Reminders` patterns relied on text inside quotes, such as a commit message, it no longer matches. Name the command instead.

## v42 (2026-11-19)

A page changed on two machines no longer stops a sync.

- When `wiki sync` can't join the two versions of a page, it keeps the other machine's and saves yours as a note in `raw/`, named `...-sync-conflict-<page>.md`. The next compile folds it back in, and flags what the two versions say differently.
- `rules/sync.md` and `rules/compile.md` say what that note is and how to compile it. The steps for settling a clash by hand stay, for the few it still leaves: a page removed on one machine and edited on the other, or a file that is not a page.
- Do: run `wiki upgrade --all`.

## v41 (2026-11-19)

The handbook now says how to finish a merge when a page was changed on two machines.

- `rules/sync.md` has a new section. `wiki sync` joins what needs no judgment and otherwise stops and names the files. The handbook used to say "stop and ask the user" and nothing more: it now has the six steps that follow the answer, since `wiki sync` can't finish a merge that is under way.
- Do: run `wiki upgrade --all`.

## v40 (2026-11-19)

Agents now record which repository uses which, so the wikis start to show how your services and libraries fit together.

- A new file, `rules/dependencies.md`. When a session sees that one repository imports, calls or reads from another, it adds a `Uses:` line to its next note. At compile, each of the two wikis gets a `wiki/dependencies.md` page with a `Uses` and a `Used by` list.
- Before an agent changes something other repositories use, it looks up who they are, in that page, with `wiki deps` and with `wiki find`, and tells you first.
- `wiki deps` already maps packages from `go.mod`, `package.json` and `pyproject.toml`. The new lines are for what those can't show: a service called over the network, a queue, a shared database.
- Do: run `wiki upgrade --all`.

## v39 (2026-11-18)

The handbook now says what an agent may do with an extension, such as Confluence, Jira or Jenkins.

- A new file, `rules/extensions.md`. Reading is the agent's to do. Publishing a wiki to Confluence, choosing what an extension watches or publishes into, and anything that then runs by itself need your word in that session. Being signed in is not a request.
- Signing in stays yours: the agent never sets an address, a user name or a token, and never answers a question an extension says is for a terminal.
- Do: run `wiki upgrade --all`.

## v38 (2026-11-15)

A finished ticket no longer closes an open item that only sat in its folder.

- `wiki jira check --close` closes an item whose heading names the ticket, as before. An item tied to the ticket only by a note's `Ticket:` line stays open, and a `Jira:` item asks, once, whether it is finished too.
- `rules/open.md` tells the agent to ask the user: on a yes it closes the item with a `Done:` line, on a no it closes only the question.
- Do: run `wiki upgrade --all`.

## v37 (2026-11-14)

An open item saved in a ticket folder is tied to the ticket, and the agent knows how to say when it isn't.

- `wiki capture` ends a note taken in a folder, or on a branch, named for a Jira ticket with a `Ticket: <KEY>` line, and `wiki jira check` can close that note's open items when the ticket is done. `rules/open.md` now tells the agent so, and to leave the line.
- An item that isn't about the folder's ticket goes in a note of its own ending `Ticket: none`, so it doesn't close with the ticket. A note about another ticket ends with that ticket's line.
- Do: run `wiki upgrade --all`.

## v36 (2026-11-14)

A repository that a wiki covers can get a wiki of its own.

- There was a rule for when repositories belong in one wiki and none for when to split one out. Now the agent proposes a split when a covered repository's work mostly stands alone: its pages are only about it and little else links to them. It never splits unasked.
- `wiki uncover <repository> --new` takes the repository off the old wiki's list and creates its wiki. The agent then moves the pages with your agreement. `wiki uncover <repository>` alone undoes a `wiki cover` made by mistake.

## v35 (2026-11-14)

The user's request comes before a compile, and a failed write never costs them their answer.

- Session start used to say to compile waiting notes before the user's request, unless more than ten were waiting. In an agent whose sandbox refuses the lock or the capture, that cost one session its whole reply. Now the request always comes first: compile at the first pause after answering, as one batch when five or more are waiting. `wiki find` already searches notes not compiled yet, so nothing in them is out of reach meanwhile.
- If a wiki command that writes fails (a lock, a capture, a sync), the agent says so in one line and carries on with what you asked.
- Do: run `wiki upgrade --all`.

## v34 (2026-11-13)

A session outside a git repository asks where it belongs, once, and remembers the answer.

- Session start in a folder that is not a repository says which wikis it used and why. When nothing you said before covers the folder, the agent asks: whether folders like it always work this way, or whether you want llm-wiki used there at all.
- Your answer is kept as a line in `workflows.md` in your shared wiki. The next session in a folder of that kind uses it, says which pattern it recognised, and asks nothing. Tell the agent if it is wrong.
- A pattern can say the wikis of the clones inside, one named wiki, or no wiki. `wiki workflows` lists them, and adds, removes and tries them.
- A new `rules/workflows.md` has the questions. Sessions inside a repository are unchanged.
- Do: run `wiki upgrade --all`.

## v33 (2026-11-12)

A note you make in Obsidian is yours until a compile files it.

- Lint used to add frontmatter to any page that lacked it, which would have made a note typed in Obsidian an official page with no source. A page with no frontmatter that no log entry names is now reported, with an offer to move its text into `raw/` as a capture.
- Lint reports `[[wikilinks]]`, which nothing here follows, and an agent rewrites them as relative markdown links.
- `wiki.sh upgrade` adds `.obsidian/` and `.trash/` to each `.gitignore`, the collection's included, so opening the wikis as a vault leaves `git status` clean.
- Do: run `wiki upgrade --all`.

## v32 (2026-11-11)

Repeated operational work gets counted, so it can become a script or a skill.

- An agent records an operational job, such as a release, a deploy, setting up an environment, a data pull or regenerating files, with a `Feedback: toil` or `Feedback: procedure` line from its first run. It used to record one only when it knew the job had been done before, which a new session never does. Writing code is not such a job.
- The line starts with the job's name, such as `Release llm-relay:`, and reuses the wording `wiki.sh patterns` shows for the same job, in an entry or in a note not compiled yet, so the sightings add up.
- Each separate request is a sighting, even in one session. Only a single command you ask for, like running the tests again, is not a repeat.
- A compile with nobody to answer leaves a ready pattern for the next session to propose. Lint removes a job seen once and not again for 180 days.
- Do: run `wiki upgrade --all`.

## v31 (2026-11-09)

A handoff's outcome closes the row its start left.

- `wiki.sh delegation log` puts the outcome in the `started` row the plugin's hook wrote, the oldest one open for the project and model, where it used to add a second row and leave the first open for good. `rules/delegation.md` says so, and asks for one outcome a handoff, in the order they began.
- Do: run `wiki upgrade --all`.

## v30 (2026-11-09)

The handbook describes the faster `wiki sync`. Nothing else changed.

- `wiki.sh sync` commits and pushes, and pulls only when the remote refuses the push or there was nothing to push. It used to pull every time. The handbook's Sync section and `rules/sync.md` say so.
- A sync that only pulled prints `up to date:`. `synced:` means something was pushed.
- An agent that needs other people's changes in the middle of a session pulls for them. Session start still pulls.
- Do: run `wiki upgrade --all`.

## v29 (2026-11-09)

Sessions record what they used to lose: a page checked and still true, something waiting on someone, a mistake caught alone, a change git doesn't see. A session that never compiled forgot the first, and the others lived only in a conversation.

- A capture can carry `Verified: <path of the page> [<short commit>]`. Compile sets that page's `verified` to the note's date, and its `commit` when the line gives one. It replaces "remember it for the next compile".
- `Waiting: <who> | <what>`, `Due: <YYYY-MM-DD> | <what>` and `Done: <what>` lines go into a new `open.md` at the wiki's root, which compile keeps as it does `patterns.md`. `rules/open.md` has the format. `wiki open` lists what is open across the wikis, and `wiki status` counts it. Agents say what is waiting on the user when a session ends.
- `Feedback:` takes a new kind, `lesson`: a mistake the agent caught itself that a rule would have prevented. It is counted and proposed like a correction.
- A change git doesn't record (under `~/.claude` or another tool's settings, a machine's configuration, an installed tool) gets a capture that names the machine. Work the user puts off goes in the owning repository's `ROADMAP.md`, or in a capture with a `Waiting:` or `Due:` line where there is none.
- The Query step that asked agents to log each lookup by hand is gone. With the plugin, a read of a page under a wiki's `wiki/` folder logs a `hit` in `stats.csv` itself, once per wiki per session, in Claude Code and in Antigravity; the MCP server already did. Every lookup now counts as a hit: misses were only ever logged by hand.
- A handoff logs its own start. The `Agent` and `Task` tools and `start_session` add a row with the result `started` to `delegation-log.csv`. `rules/delegation.md` says to record the outcome once the work is checked, and `wiki delegation` shows a started row under OPEN, not as a success.
- Do: run `wiki upgrade --all`. It adds `open.md` and `rules/open.md` to each wiki.

## v28 (2026-11-05)

Reminders: a rule reaches the agent at the moment it applies. A rule read at session start is often out of mind two hours later, and a session missed one that way on the day this was written.

- A wiki's `wiki/conventions.md` takes a `## Reminders` section, one line per reminder: `` - before bash `git push`: Check that the hooks ran. `` or `` - on edit `payments/*`: Money is in cents. ``
- `before` stops the first matching call once and gives the rule as the reason, so the agent reads it before acting. The same call made again goes through. `on` adds the rule as context, which arrives with the call's result.
- `bash` matches text a command contains, `edit` a file being edited (by its path in the project), and `tool` a tool's name. `*` matches anything.
- The shared wiki's reminders apply in every project, and a project wiki's in its own. Each is given once a session, and again after a compaction.
- It runs through the Claude Code plugin's hooks. Other agents don't get reminders yet, so keep each rule in `For agents` as well.
- `rules/compile.md` says when to add one: for a rule that was missed, not for every rule. `wiki lint` reports a line under `## Reminders` it can't read.
- Do: nothing is needed. To try it, add a `## Reminders` section to a wiki's `wiki/conventions.md` and start a new session.

## v27 (2026-10-30)

Agents can tell you, and llm-wiki's maintainer, what got in their way. It's off until you turn it on.

- `wiki setup feedback` picks one of three: `off`, `notes` (agents keep notes on this machine for you to read) or `share` (the same, and you can file one as an issue on llm-wiki's GitHub after reading it). The notes stay outside the collection, so they never sync to teammates.
- With it on, `wiki start` prints a `Feedback on llm-wiki` section, and the handbook's new `rules/feedback.md` says what's worth a note (a bug, friction, a docs conflict, an idea, each with evidence), at most one per session and never mid-task. Agents save it with `wiki feedback add`.
- `wiki feedback` lists the notes, `show` prints the issue it would file, `send` files it only after you read it and say yes (with `gh`, or a filled-in form in the browser), and `dismiss` drops one. Drafts have paths, emails, git remotes, and the names of your projects and wikis replaced, and `gitleaks` checks them when it's installed. `wiki status` lists notes waiting under To do.
- Do: run `wiki setup feedback` and choose. `share` helps the most; you still read every note before it goes anywhere.

## v26 (2026-10-30)

Each project's own definition of done, and the tools its work needs. Gemini resuming work in a project skipped checks Claude makes, such as CI after a push, because they came from Claude's app, not from the wiki.

- A project wiki's `wiki/conventions.md` takes `## For agents` (the project's procedures) and `## Tools` (one line per tool: `- gh (cli): what it's for`, `- supabase (mcp): ...`). `wiki start` prints both after the shared wikis' sections, and marks each `cli` tool installed or not. Nothing in the page is run.
- The handbook says to follow the project's `For agents` like the shared one, to tell the user when the work needs a listed tool the agent doesn't have instead of skipping the step, and to capture procedures and tools as they're learned. `rules/compile.md` says where they go.
- `wiki setup tools` offers, one tool at a time, to let Claude Code and Antigravity run the command-line tools your wikis list without asking.
- Do: nothing needed. To start, tell a session in a project "record this project's procedures and tools", or add them to its `wiki/conventions.md` yourself, then run `wiki setup tools`.

## v25 (2026-10-29)

A shorter core. Every session reads `AGENTS.md`, so what only some sessions need moved into `rules/`: about 3,000 words became about 2,300.

- "Other wikis" keeps the two rules every session needs, Ownership and Cite, don't copy. Finding peers, shared wikis, lookup by name, search, and missing wikis moved to `rules/peers.md`.
- "Sync" is one paragraph: run `wiki.sh sync` after each compile, never rebase, stash or `--no-verify`. Committing by hand, merge conflicts and refused commits moved to a new `rules/sync.md`.
- "Capture" leads with `wiki.sh capture` (and `--file`), with the by-hand naming rules after it.
- Do: nothing. Sessions upgrade the wikis on their own.

## v24 (2026-10-29)

No more summary page per source. Each raw note used to get a page in `wiki/sources/` that only pointed at the pages it fed: one more file written per note at every compile. The collection had 59.

- A compile records each note in its `log.md` entry instead: `wiki log <wiki> ingest "<title>" --source raw/<file> ...` writes a `- source:` line. A note counts as compiled when a log entry names it, a page lists it in `sources:`, or its old summary page exists. Existing summary pages stay, and nothing needs migrating.
- `rules/compile.md` drops the summary-page step. `wiki pending`, `status`, `lint`, the weekly report and the Claude Code hook all decide "compiled" the same way.
- Do: if you share a collection, update everyone's plugin (or pull everyone's clone) before the next compile. Someone still on v23 decides "compiled" by summary pages, so they would see notes compiled under v24 as waiting and compile them again.

## v23 (2026-10-29)

Session start in one call, and staleness that counts commits. Both from the test with Gemini, which skipped the session-start pull in every run.

- `wiki start` finds the wiki for the folder you're in, pulls the collection, and prints what session start reads: this wiki's index, each shared wiki's index and `For agents` section, and what waits. A failed pull is a warning, not an error. The handbook's session start runs it, and keeps the steps by hand for agents without the script.
- The session line for other agents (`wiki claude --print`) runs `wiki start` instead of `wiki which`.
- `wiki stale` and `wiki lint` also report a page whose `commit` is 50 or more commits behind its repository, a commit the repository doesn't have, and a bare hash in a wiki that covers several repositories. They find repositories under the journal's `code_dirs`. Without a clone, days still apply.
- With Antigravity installed, `wiki setup` offers an llm-wiki plugin for it: a rule naming the wikis, a SessionStart hook that runs `wiki start` and gives the conversation its output, and the llm-wiki skill. `wiki capture --file` reads a note from a file, so agents can capture without a pipe or heredoc. `delegation.md` names Gemini's tiers next to Claude's.
- Do: run `wiki setup --new`. It updates the session line in `~/.claude/CLAUDE.md`, and with Antigravity installed it offers the plugin; quit and reopen Antigravity once after adding it. If you put the session line in another agent's file, such as `~/.codex/AGENTS.md`, replace it with the new output of `wiki claude --print`.

## v22 (2026-10-29)

From the first test with an agent other than Claude (Gemini in Antigravity) and its review of this repo.

- `rules/compile.md` names `wiki index`, which writes index lines from each page's summary, and `rules/lint.md` says to run `wiki lint` first for the mechanical checks.
- `wiki lint` also reports `sources:` entries whose file in `raw/` doesn't exist.
- `wiki find` also searches page text, so an identifier or error string that no summary mentions still finds its page. The handbook's query steps use it before searching `raw/`.
- An accepted pattern seen again after its accepted date is marked `AGAIN` in `wiki patterns`, counted in `wiki status`, and listed in the weekly report: the fix isn't working.
- `wiki status` and `wiki pending` say when they can't read a wiki's `raw/`, as inside an agent's sandbox, instead of reporting nothing waiting.
- Do: nothing. Sessions upgrade the wikis on their own. If you run an agent in a sandbox, allow `~/wikis` there.

## v21 (2026-10-28)

Fitting in with real setups, from a review of two weeks of use.

- Status pages, such as work in progress or open questions, carry an `as_of` date and are rewritten when the state changes, not appended to.
- A newer version of a captured document supersedes the older one at compile, instead of both being merged.
- About people, wikis keep only role, ownership, and how to work with them.
- Reports and standups follow the user's own reply style where it differs from the default shapes.
- The session hook gives sessions the plugin's stable `wiki` command, not a path that changes with every update. `wiki which` suggests close matches and the `wiki cover` fix. `/llm-wiki:save` also writes the session's journal lines.
- `wiki setup` tries your normal SSH before asking for a key, and explains a failed push test: an https remote, a key that wasn't accepted, a blocked port, or a missing repository.
- Do: nothing. Sessions upgrade the wikis on their own.

## v20 (2026-10-28)

Commands for the mechanical parts of capturing and compiling. A review of two weeks of real use found agents rounding capture times, skipping the `Captured:` line, and spending dozens of shell calls on locks, log entries and pulls, which also failed on a dirty collection.

- `wiki capture <wiki> <slug>` saves a note piped on stdin, named from the clock and never overwriting, with the `Captured:` line added. `--copy FILE` stores a document unchanged.
- `wiki lock <wiki>`, `--release` and `--renew` run the compile lock.
- `wiki log <wiki> <type> [title]` appends a well-formed `log.md` entry and prints its counts.
- `wiki sync <wiki>` commits only that wiki's folder, pulls with a merge, and pushes. A rebase-pull failed whenever another wiki had uncommitted notes, so the handbook now says to pull with a merge, never a rebase or a stash.
- `wiki delegation log` records a handoff, and `wiki journal backfill --done` removes the digest, which an agent's own delete could be refused.
- The handbook names each command, and keeps the steps by hand for agents without the script.
- Do: nothing. Sessions upgrade the wikis on their own.

## v19 (2026-10-28)

Knowledge that holds beyond one project now reaches every project. Audits of two collections found general lessons stuck in project wikis, sessions that rarely opened the shared wiki, and corrections saved to the agent's own memory, where no other repository could see them.

- Every session reads the shared wiki's index, and the `For agents` section of its conventions page, at session start, not only when its own wiki can't answer.
- Before each capture, the agent asks whether another repository needs it. If so, it goes in the shared wiki or the owning wiki. The handbook now lists what belongs in the shared wiki: how you want agents to work, how shared libraries, internal tools and vendors behave, pipelines and environments, team practice, and guild decisions.
- Knowledge goes in the wiki, not in the agent's own memory, which only reaches sessions in one folder. The plugin's session hook repeats this every session.
- The shared wiki gets `wiki/conventions.md`, with `For agents` (working agreements) and `For code` sections. Setup and upgrade create it. Repeated corrections about how agents work land there.
- Compile looks for a topic in other wikis before starting a page. Lint reports duplicated facts, stale copies after a rename, broken cross-wiki citations, project pages whose lesson holds elsewhere, and shared pages that lean on one project.
- A session that finds its wiki some other way than by name runs `wiki cover`, so the next one finds it by name.
- The weekly report counts recorded corrections, and flags a busy week with none.
- Do: nothing. Sessions upgrade the wikis, and the upgrade creates the conventions page. Then fill in its `For agents` section with your working agreements, or ask a session to.

## v18 (2026-10-28)

- Bulk compile. Five or more waiting notes, as after `wiki seed`, are compiled as one batch: read together, planned by topic, and each page written once, instead of rewriting the same page once per note.
- `wiki pending <wiki> --show` prints a wiki's waiting notes in one go, so an agent reads twenty documents in one step. `wiki pending` lists what waits in every wiki.
- With more than ten notes waiting, a session does what you asked first and compiles at the next pause, instead of making you wait.
- Do: nothing. Sessions upgrade the wikis on their own.

## v17 (2026-10-28)

- Team skills. When a repeated procedure becomes a skill, it now lives in the wiki that owns it, as `skills/<name>/SKILL.md`, instead of in one person's `~/.claude/skills`. Everyone who syncs the collection gets it, and a fix reaches everyone.
- `wiki skills` lists them. `wiki skills link` links them into `~/.claude/skills` for Claude Code. The plugin links new ones at every session start, and `upgrade` and `setup` link them too. A skill of yours with the same name is left alone.
- Skills keep the steps and cite wiki pages for facts, so a corrected page corrects the skill. Each wiki's index lists its skills, so other agents can follow them as how-tos.
- `wiki seed` also takes a repository's agent instructions (`CLAUDE.md`, `AGENTS.md`, Cursor and Copilot rules) and its `.claude/skills/`.
- Do: nothing. Sessions upgrade the wikis on their own. To share a skill you already have, move its folder into `~/wikis/global/skills/` or a project wiki's `skills/`, then run `wiki skills link`.

## v16 (2026-10-28)

- Hit-rate stats. Agents log one line per question they check a wiki for, `hit` or `miss`, to `stats.csv` in the collection. It stays on each machine. `wiki stats` shows each wiki's hit rate, so you can tell which wikis earn their keep.
- `wiki seed [<repo>]` starts a wiki from a repository's own docs: its README, top-level guides, `docs/`, and decision records. It copies them into `raw/`, with a note saying where they came from, and the next session compiles them. With the plugin, a session in a repository with no wiki offers to do this.
- With the plugin, a session that was just compacted is asked to capture what the summary holds that the wiki doesn't.
- `wiki standup` lists at most 15 commits per repository, newest first, and says how many it left out. The `max_commits` journal setting, or `--max`, changes it. Detailed reports list them all.
- Do: run `wiki upgrade --all`. It also adds `stats.csv` to the collection's `.gitignore`.
- Do: run `wiki setup --new` to see the new `max_commits` setting.
- Do: in a repository whose wiki is empty or missing, try `wiki seed`.

## v15 (2026-10-28)

- Secret scan. A pre-commit hook runs `gitleaks` over every commit to the collection, or to a wiki that is its own repo, and refuses one that holds a key, token or password. `init --git`, `new --git`, `upgrade` and `setup git` install it. A wiki inside a project's repo never gets it.
- When a commit is refused, agents replace the secret with `[REDACTED]`, even in `raw/`, commit again and tell you. A false positive needs your OK: add its fingerprint to `.gitleaksignore` at the top of the repo.
- An existing pre-commit hook, or a `core.hooksPath` setting, is left alone. Upgrade says how to call the scan from yours.
- Without `gitleaks` the hook lets commits through with a warning. `./wiki.sh status` says when commits aren't scanned.
- Do: install gitleaks (`brew install gitleaks`), then run `./wiki.sh upgrade --all`.

## v14 (2026-10-28)

For collections shared by a team, or by one person on several machines.

- Two people compiling the same wiki no longer stop on a git conflict in `index.md` or `log.md`. Each wiki's new `.gitattributes` tells git to keep both sides' lines. Lint now reports an index line left twice by such a merge.
- `delegation.md` is git-ignored, like its log. It holds one person's preferences, and in a shared collection coworkers were overwriting each other's mode.
- `./wiki.sh status` flags a wiki whose handbook is newer than your template, as happens when a coworker upgrades a shared wiki first. `upgrade` leaves such a wiki alone and tells you to pull the template.
- Do: run `./wiki.sh upgrade --all`. It adds `.gitattributes` to every wiki and `delegation.md` to the collection's `.gitignore`.
- Do: if upgrade says the delegation files are tracked from before, run the `git rm --cached` command it prints, then commit. Each machine keeps its own copy.

## v13 (2026-10-28)

- Fix: a wiki an agent creates by hand for another repository now gets `patterns.md`, as `wiki.sh new` already did. `rules/peers.md` was missing that step.
- `wiki.sh new` refuses names with spaces or characters a repository name can't have, and resolves `..` in paths. `wiki.sh find` no longer matches index headings.
- Do: run `./wiki.sh upgrade --all`. It also adds `patterns.md` to any wiki that lacks one.

## v12 (2026-10-27)

- Delegation. Sessions hand large, self-contained work whose results can be checked, like test runs, file sweeps and boilerplate, to sub-agents on cheaper models. Design, debugging and review stay in the session.
- `~/wikis/delegation.md` holds your preferences: a mode (`off`, `ask`, `auto`), a table of which kind of work goes to which model and effort, and an Auto list of kinds approved without asking. The default is `ask`.
- After you approve the same kind of handoff three times, the session offers to add it to the Auto list. Each handoff is logged, and `./wiki.sh delegation` shows how often each kind needed fixing or redoing.
- The session line in `~/.claude/CLAUDE.md` now points every session at `delegation.md`.
- Do: run `./wiki.sh setup --new` to pick a mode and refresh the session line. Edit the table in `~/wikis/delegation.md` to match the models you use.

## v11 (2026-10-27)

- Repeat feedback becomes a fix. When you correct an agent, paste review comments on code it wrote, or it repeats a procedure or mechanical work, the agent records a `Feedback:` line. Compile tallies them in each wiki's `patterns.md`.
- When a pattern repeats (3 times, or twice in review comments or across repositories), the agent proposes a fix once, with the evidence: a convention, a note in a shared library's wiki, a skill, or a small script.
- Agents check code against the conventions pages that apply before calling it done: the project's, the shared wiki's, and those of the internal libraries it calls.
- `./wiki.sh patterns` shows every wiki's patterns and which are ready. `./wiki.sh status` flags `pattern(s) ready`.
- Do: paste merge request review comments into the session that wrote the code. That is the evidence that stops the same comment coming back.

## v10 (2026-10-22)

- Journal backfill. `./wiki.sh journal backfill --since 14d` digests your past Claude Code sessions into `journal/backfill.md`. Ask an agent to "backfill my journal" and it writes entries for those days, then deletes the digest.
- `./wiki.sh journal note` takes `--day` and `--at`, so entries can go on past days.
- Do: to fill in the last two weeks, run `./wiki.sh journal backfill`, then ask an agent to backfill your journal.

## v9 (2026-10-22)

- Work journal. Agents add one line per stopping point for work that leaves no commit: an investigation, a review, a dead end.
- `./wiki.sh standup` gathers your commits, journal lines, wiki notes, work in progress, and open checks. Ask an agent "what did I do yesterday" and it writes the standup.
- The journal is on by default and stays on this machine. It is never committed unless you set `commit=yes`.
- Do: pick the journal settings with `./wiki.sh setup journal`, or turn it off with `./wiki.sh journal off`.

## v8 (2026-10-07)

- Compile now runs at session start and whenever five notes are waiting, not only at a pause. Backlogs clear on their own.
- Agents capture less: decisions, direction, and what the code doesn't show. Finished work is no longer a capture.
- Lint runs on its own after 10 ingests.
- Timestamps come from the clock, never estimated. Wiki changes are committed once per compile, with messages starting `<wiki>:`.
- `./wiki.sh status` flags `compile due` and `lint due`.

## v7 (2026-10-01)

- A wiki covers a project, not a repository. A project with several repositories lists them in `repos.md`.
- `./wiki.sh cover <wiki> <repo>...` records that, and `./wiki.sh which <repo>` finds the wiki for a repository.
- Do: run `./wiki.sh claude` again. The session line changed so sessions look wikis up with `which`.
- Do: for a project split across several wikis, pick one, `cover` the other repositories, and ask an agent to move the pages.

## v6 (2026-09-30)

- The handbook split into a short core that loads every session and `rules/` files read on demand. Each session loads about a third less.
- Pages carry `verified` and `commit` stamps. Agents check a claim against the code before acting on it and file a correction when it no longer holds.
- `./wiki.sh stale` lists pages not verified in a while.
