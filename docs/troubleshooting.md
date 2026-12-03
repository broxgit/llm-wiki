# Troubleshooting

`wiki status` is the first thing to run. It lists every wiki, and under **TO DO** each thing that's off, with the command that fixes it. In Claude Code, `/llm-wiki:status` does the same.

Below, each entry starts with what you see: the message llm-wiki prints, word for word where there is one. Search this page for a few words of it. Then why it happens, then what to do. Where a message names `./wiki.sh` or a long path in place of `wiki`, it is the same command.

## Claude Code and setup

- **The agent ignores the wiki, or says it has never heard of it.** It never loaded the handbook.
  - Plugin: in a terminal, `claude plugin list` should show `llm-wiki@llm-wiki` as enabled. A session started before you installed it doesn't have it, so start a new one. In the desktop app, quit and reopen it if a new session still doesn't. Ask the session "what does your llm-wiki session context say?" to check.
  - Without the plugin: run `wiki claude`, or paste the line from [A session that's already running](other-agents.md#a-session-thats-already-running). In Claude Code, `/context` lists the instruction files that loaded.
- **`zsh: command not found: wiki`, or `bash: wiki: command not found`.** The `wiki` command isn't linked onto your `PATH` yet.
  - Plugin: run `~/.claude/plugins/data/llm-wiki-llm-wiki/bin/wiki link`, then open a new terminal. If that file doesn't exist, start a Claude Code session once first.
  - Clone: `mkdir -p ~/.local/bin && ln -s <clone>/wiki.sh ~/.local/bin/wiki`.
  - Either way, `~/.local/bin` must be on your `PATH`. `wiki link` offers to add it to your shell's startup file.
- **`error: the plugin hasn't written its wiki command yet. Start a Claude Code session once, then rerun this.`** The plugin writes its `wiki` command when a session starts. Start one, close it, and run the command again.
- **`wiki: can't find the llm-wiki plugin. Check it with: claude plugin list`.** Claude Code's record of the plugin points at a folder that's gone. Run `claude plugin list` to check it's installed, and reinstall it if not.
- **`error: setup asks questions, so it needs a terminal.`** Something ran `wiki setup` where nobody can answer, such as an agent. Ask the agent to walk you through setup instead: in Claude Code, type `/llm-wiki:setup`. With another agent, ask it to run `wiki setup --guide` and follow it with you. `wiki setup --list` shows the current values anywhere.
- **`error: setup's answers turn on work that runs with nobody watching, so a person answers them at a terminal, not an agent.`** An agent ran `wiki setup` in a shell that looks like a terminal. Some answers turn on work that runs with nobody watching, so you answer them yourself: run the command it names in a terminal. The agent's way is `wiki setup --guide`.
- **`error: … so a person does it at a terminal, not an agent. Do: run this yourself in a terminal: <command>`.** The command turns on something that runs with nobody watching: `wiki compile on`, `wiki extensions add <name>`, a shorter `wiki extensions every`, `wiki extensions schedule on`, or the `watch` command of GitHub, GitLab or Jenkins on a new clone or job. A session can't run it. Copy the command it gives into a terminal. Turning one off, taking a clone off watch and a longer `every` stay open to a session. [Extensions](extensions.md#what-an-agent-may-do-and-what-only-you-may) lists them.
- **`setup: never run on this machine.`** in `wiki status`. Do it once: `/llm-wiki:setup` in a Claude Code session, or `wiki setup` in a terminal.
- **`plugin: auto-update is off, so fixes don't arrive. Run: wiki setup plugin`.** Claude Code turns auto-update off for marketplaces outside Anthropic's own. Run `wiki setup plugin` in a terminal to turn it on.
- **The agent can't read or write the wiki.** It lacks access to `~/wikis`. Start Claude Code with `--add-dir ~/wikis`, or approve the prompt the first time it reaches for the folder. In the desktop app, add the folder to the session.
- **`can't read raw/, likely an agent's sandbox.`** in `wiki status`, or **`pull: that looks like an agent's sandbox blocking ~/wikis/.git.`** at session start. The agent runs in a sandbox that doesn't let it into `~/wikis`. Run the command outside the sandbox, or allow `~/wikis` in the agent's sandbox settings.
- **Tab completion doesn't work.** Run `wiki setup completion`, then open a new terminal. `wiki setup --list` shows whether it's on. The line goes in `~/.zshrc` for zsh, in `~/.bash_profile` for bash on a Mac, and in `~/.bashrc` for bash on Linux, the file a new terminal reads. A Mac that got the line in `~/.bashrc` from an older llm-wiki keeps it there, and Terminal doesn't read that file on its own. Add `[ -f ~/.bashrc ] && . ~/.bashrc` to `~/.bash_profile`.

## Obsidian

[llm-wiki in Obsidian](obsidian.md) has the setup steps.

- **The status bar says `wiki: command not set up`, or a command says `The wiki command for this computer isn't set.`** The plugin doesn't know where `wiki` is on this computer. In a terminal, run `wiki obsidian --plugin`, then restart Obsidian. The same after moving or reinstalling llm-wiki.
- **Obsidian says "Vault not found" when `wiki obsidian` opens it.** Obsidian hasn't been shown the folder yet. In Obsidian, choose **Open folder as vault** and pick your wikis folder, once. After that `wiki obsidian` opens it.
- **No `llm-wiki` commands in the command palette.** The plugin is off. Open **Settings**, then **Community plugins**. If it says restricted mode is on, choose **Turn on community plugins**. Then switch llm-wiki on in the list. If llm-wiki isn't in the list, run `wiki obsidian --plugin` and restart Obsidian.
- **`llm-wiki: this vault isn't a wiki collection (it has no WIKIS.md), so nothing was run.`** The plugin only works in the vault that holds your wikis, the folder with `WIKIS.md` at its top. Open that vault.
- **A note in `inbox` isn't taken.** It is left while it is empty, larger than 200 kB, not a `.md` file, or changed in the last two minutes, so a note still being typed or still arriving from a sync is never cut in half. `wiki inbox` says why each was left, and `wiki inbox --now` takes the ones that are only too new.
- **`~/wikis/<wiki> has no backup and isn't shared: it is kept on this machine only.`** from Sync or `wiki sync`. The folder has no git and no history. Where an app such as Obsidian Sync carries the folder, run `wiki history on "Obsidian Sync"`. Otherwise `wiki setup git`.
- **`error: ~/wikis is a git repository, which already keeps every version. There is nothing to turn on.`** from `wiki history on`. Setup made the folder a git repository, which keeps every earlier version already. Nothing more is needed.
- **`error: the history is kept with git, which isn't on this machine.`** `wiki history` uses git in the background. Install git, as [What you need](obsidian.md#what-you-need) says. You never have to use it yourself.
- **The plugin stopped working after an update.** It is a copy. Run `wiki obsidian --plugin` again and restart Obsidian.
- **Links come out as `[[like this]]`, or pasted images land outside the wiki.** The vault has settings of its own, so the starter ones weren't written. `wiki obsidian --no-open` prints the ones to set.

## Day to day

- **Notes pile up in `raw/` and never become pages.** `wiki status` marks the wiki `<- compile due` at five waiting notes. A session compiles waiting notes after it has answered you, at the first pause, and as soon as five are waiting. Say "compile", or run `/llm-wiki:compile`, to do it now. `wiki compile on`, which you run in a terminal, has session start compile them in the background instead.
- **`compile: the last background compile of <wiki> failed`** in `wiki status`. A compile nobody watched didn't finish. Run the `tail` command it gives to read the end of its log, then `wiki compile <wiki>` to try again.
- **`held: … has held the lock on ~/wikis/<wiki> since …`** and nothing compiles. Another session is compiling, or one crashed while compiling. A lock older than 30 minutes is ignored. If you're sure no session is compiling, `wiki unlock <wiki>` frees it right away.
- **`<- lint due`** in `wiki status`. Ten compiles have passed since the last health check. Ask an agent to "lint" the wiki.
- **Knowledge landed in the wrong wiki.** Tell the agent where it belongs. It asks before moving pages.
- **It saves too much or too little.** Tell it. Corrections are tallied, and a repeated one becomes a rule. To change the rule for everyone, see [Maintaining](maintaining.md).
- **An answer came from an out-of-date page.** Tell the agent what changed. It files a correction. `wiki stale` shows what else hasn't been checked in a while.
- **`no wiki covers <repository>`** from `wiki which`, for a repository that has a wiki. Its folder name differs from the wiki's. Run `wiki cover <wiki> <repository>`.

## Git and updates

- **`<- behind template`**, or **`handbook behind template`** in `wiki status`. A wiki's handbook is older than your llm-wiki. With the plugin, the next session upgrades it on its own. Otherwise `wiki upgrade --all` brings every wiki up to date, then says what changed and what to do next. Outside git it keeps the old handbook as `AGENTS.md.bak`.
- **`<- ahead of your template`**, or **`ahead of this plugin's template`**. A teammate upgraded the wiki with a newer llm-wiki. Run `wiki update`, then start a new session.
- **`plugin: this is an old copy`.** A Claude app or session started before the update still runs the old plugin, and its session hook points `wiki` back at it. Quit and reopen the Claude app, restart terminal sessions, then start a new session.
- **A session says Claude Code blocked `wiki sync` (or another wiki command).** Claude Code asks before a session pushes to a remote, and a session can't give itself permission. Run `wiki setup permissions`, which adds allow rules for the wiki commands that write to `~/.claude/settings.json`, or `wiki permissions` to print them and paste them in yourself. New sessions use them.
- **A pull fails with "cannot pull with rebase: You have unstaged changes".** Another wiki has notes waiting, uncommitted, and a rebase won't run around them. `wiki sync <wiki>` commits just that wiki and, when it has to pull, pulls with a merge, which doesn't mind them. Never stash in `~/wikis`.
- **`push failed:`** during setup's push test. It says why, and the fix:
  - `The remote is an https URL`: switch it to `git@…`, as it shows.
  - `didn't accept the key`: the key isn't on your account there, or its passphrase isn't loaded. Load it once, on a Mac with `ssh-add --apple-use-keychain <key>`, on Linux with `ssh-add <key>`.
  - `Couldn't reach`: your network blocks port 22. Set up SSH over port 443 in `~/.ssh/config`.
  - If your normal SSH works for the host (`ssh -T git@gitlab.com`), you don't need to name a key: run `wiki setup git.identity` and answer `-`.
- **An agent's commit won't push.** Run `wiki setup git`. It sets the repository's commit email and SSH key and test-pushes. A machine with a work key and a personal key usually needs the key named for this repository.
- **`llm-wiki: commit refused. A staged file holds what looks like a secret (above).`** The agent replaces it with `[REDACTED]` and commits again. If it isn't a secret, add the `Fingerprint` line gitleaks printed to `.gitleaksignore` at the top of the collection.
- **`llm-wiki: gitleaks isn't installed, so this commit wasn't scanned for secrets.`**, or **`secrets: commits aren't scanned`** in `wiki status`. Install [gitleaks](https://github.com/gitleaks/gitleaks): on a Mac, `brew install gitleaks`. On Linux, use your package manager if it has it, or a release from its GitHub page.
- **A safety check refused to delete `journal/backfill.md`.** Run `wiki journal backfill --done`, which removes it.
- **A merge conflict in a page.** The agent stops and asks. Resolve it like any git conflict. Conflicts in `index.md` and `log.md` resolve on their own.

## Extensions and the helper

- **`can't check the certificate of https://…: it is signed by an authority Python doesn't know, as it is behind a company proxy.`** from Jira, Confluence or Jenkins. Your network checks secure connections through a company proxy. Run the command it gives, `wiki extensions certs <https://address>`, in a terminal. See [Extensions](extensions.md).
- **`extension <name>: on, but not ready`** in `wiki status`. The extension needs something before it can work, such as a sign-in. Run `wiki extensions setup <name>`.
- **`helper: none, so the ported commands run their slower built-in code.`** The compiled helper, which makes some commands faster, isn't downloaded. Nothing is lost. `wiki helper fetch` gets it.
- **`the download from … doesn't match helper.lock, so it was thrown away`.** A downloaded helper is checked before it runs, and this one didn't match what this version of llm-wiki expects. Commands carry on without it. Try `wiki helper fetch` again later. If it keeps failing, [open an issue](https://github.com/broxgit/llm-wiki/issues).
