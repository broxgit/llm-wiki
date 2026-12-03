# Set up with another agent

Use your wikis from Codex, Antigravity, Cursor, Gemini CLI, the Claude desktop app's **Chat** tab, claude.ai, Microsoft 365 Copilot, or Claude Code without the plugin. Any agent that can read and write files on your machine and run commands works, with any model. About ten minutes.

Using Claude Code, including the desktop app's **Code** tab? [The plugin](claude-code.md) is less work. Already have it? You can add any agent below with one command: see [If you have the Claude Code plugin](#if-you-have-the-claude-code-plugin).

```mermaid
flowchart TB
    agents["<b>Agents that read and write</b><br/>Claude Code, Codex, Cursor, Antigravity,<br/>or any agent that can read your files"]
    chat["<b>Claude desktop app, Chat tab</b><br/>through a small local server"]
    obsidian["<b>Obsidian, or any editor</b>"]
    wikis["<b>Your collection: one folder, ~/wikis</b><br/>global/: what holds everywhere<br/>one wiki for each project<br/>inbox/: notes you type"]
    remote["<b>A private GitHub repository</b><br/>if you use git"]
    team["<b>Teammates' collections</b>"]
    web["<b>claude.ai Projects,<br/>Microsoft 365 Copilot</b>"]
    agents <-->|"read pages, save notes,<br/>turn notes into pages"| wikis
    chat <-->|"search, read,<br/>save notes"| wikis
    obsidian <-->|"read pages,<br/>type notes"| wikis
    wikis <-->|"sync"| remote
    remote <-->|"sync"| team
    remote -->|"read only"| web
```

## What each agent gets

| Agent | How to set it up | Starts each session with its wiki | Finds pages for each message | Reminders at tool calls | Saves notes | Compiles | Runs commands |
|---|---|---|---|---|---|---|---|
| Claude Code | [The plugin](claude-code.md) | Yes | Yes | Yes | Yes | Yes | Yes |
| [Codex](#codex) | `wiki setup codex` | Yes, and again after compaction | Yes | No | Yes | Yes | Yes |
| [Antigravity](#antigravity) | `wiki setup antigravity` | Yes | Yes | Yes | Yes | Yes | Yes |
| [Cursor](#cursor) | `wiki setup cursor`, or nothing with the Claude Code plugin | Yes | No | No | Yes | Yes | Yes |
| [Gemini CLI and other agents](#gemini-cli-and-other-agents) | A line in its instruction file | The agent runs `wiki start` because the line says to | No | No | Yes | Yes | Yes |
| [Claude desktop Chat tab](#the-claude-desktop-apps-chat-tab) | `wiki setup chat`, on a Mac | Through its tools, when your preferences say to | When it searches | No | Yes | No: a later session compiles | No |
| [claude.ai](#claudeai) | A Project that reads your GitHub repository | Reads the files you selected | No | No | No | No | No |
| [Microsoft 365 Copilot](#microsoft-365-copilot) | `wiki setup microsoft-copilot` | Reads the index in your GitHub repository | No | No | No | No | No |

- **Starts each session with its wiki:** a hook runs `wiki start` for the repository and hands its output to the session: the wiki that covers it, a pull, the indexes, the agreements under `For agents`, and what waits.
- **Finds pages for each message:** a hook searches every wiki for the words of your message and hands over the few pages and notes that fit.
- **Reminders at tool calls:** the wikis' [reminders](using.md#reminders), handed over just before the tool call they apply to.
- **Compiles:** turns saved notes into wiki pages. It needs an agent that can edit files and run commands. Notes saved from a chat app wait for one.

## Install

### If you have the Claude Code plugin

No clone is needed. The plugin's `wiki` command already works for every agent. If `wiki` isn't a command in your terminal yet, run `~/.claude/plugins/data/llm-wiki-llm-wiki/bin/wiki link` once.

Then add each agent you use:

```bash
wiki setup codex
wiki setup antigravity
wiki setup cursor
wiki setup chat
```

Each one says what it will change and asks first. For any other agent, `wiki claude --print` prints the line to put in its instruction file: see [Gemini CLI and other agents](#gemini-cli-and-other-agents).

`wiki setup` on its own also notices Codex, Antigravity, Cursor and the Claude desktop app, and offers each one. Or ask your agent to walk you through it: in Claude Code, `/llm-wiki:setup`. In Codex, Antigravity and Cursor, the same walkthrough is the `wiki-setup` skill.

### Without Claude Code: a clone

1. Clone this repo. Anywhere is fine.

   ```bash
   git clone https://github.com/broxgit/llm-wiki.git ~/dev/llm-wiki
   ```

2. Make `wiki` a command, so the steps below work from any folder. Link it into a folder on your `PATH`, such as `~/.local/bin`:

   ```bash
   ln -s ~/dev/llm-wiki/wiki.sh ~/.local/bin/wiki
   ```

   Or skip this and run `./wiki.sh` in the clone wherever the docs say `wiki`.

3. Run setup:

   ```bash
   wiki setup
   ```

   It asks one question at a time, and Enter takes the suggested answer. It creates your wiki collection in `~/wikis` with a shared wiki, `~/wikis/global`, offers to keep its history with git, and walks through the [work journal](using.md#work-journal-and-standups). It notices Codex, Antigravity, Cursor and the Claude desktop app, and offers to set each one up. For Claude Code without the plugin, it adds the session line to `~/.claude/CLAUDE.md`.

4. Install [gitleaks](https://github.com/gitleaks/gitleaks), which stops agents from committing a secret. On a Mac: `brew install gitleaks`. On Linux, use your package manager, or a release from gitleaks' GitHub page.

Joining a team that already has a shared collection? Do [Teams](teams.md#join-a-shared-collection) before step 3.

### Give your agent access

An agent sandboxed to one project folder needs `~/wikis` added as an extra folder, and with a clone, the clone too.

- **Claude Code without the plugin:** start it with `claude --add-dir ~/wikis --add-dir ~/dev/llm-wiki`, or approve the prompt the first time it reaches for each folder.
- **The Claude desktop app:** add both folders to the session.
- **Antigravity, Codex and Cursor:** see each one's section below.

## Point every session at its wiki

Codex, Antigravity and Cursor get a hook that does this. Any other agent gets one line in its user-level instruction file, which covers every repository on the machine. It tells each session to run `wiki start`, find the wiki for the repository it's in, and read its handbook.

### Codex

`wiki setup codex` adds an llm-wiki plugin for Codex, the counterpart of the Claude Code plugin. It installs the plugin with the `codex` command. It sets up three things:

- **A plugin with three hooks.** At session start, it runs `wiki start` for the repository and hands its output to the session. After compaction, it tells the session to capture what the summary holds before answering. When you send a message, it searches every wiki for the message's words and hands over the few pages and notes that fit. The plugin lives in `~/.codex/llm-wiki`, a local marketplace that setup adds and installs with the `codex` command.
- **A line in `~/.codex/AGENTS.md`** that says where your wikis are and that the hook runs `start`. It replaces the session line if you pasted one there before.
- **The llm-wiki skill and your team skills,** linked into `~/.codex/skills`, and the slash commands as skills: `wiki-setup`, `wiki-status`, `wiki-save`, `wiki-compile`, `wiki-standup` and `wiki-tour`.

**Trust the hooks once.** Codex runs a plugin's hooks only once you trust them, and the desktop app doesn't ask. Run `codex` in a terminal once. It says 3 hooks need review: type `/hooks` and trust them all, SessionStart, PostCompact and UserPromptSubmit. The first two run your `wiki` command with `__codex-start`, the third with `__codex-prompt`. They stay the same across llm-wiki updates, so you trust them once. If you set Codex up before the UserPromptSubmit hook existed, run `wiki setup codex` to add it, then trust it the same way.

**Its sandbox.** Codex's sandbox blocks writes inside `~/wikis/.git`, even when `~/wikis` itself is writable. Hooks run outside it, so the pull at session start works. `wiki sync`, which commits, runs inside it: approve it to run outside the sandbox when Codex asks.

### Antigravity

`wiki setup antigravity` adds an llm-wiki plugin for Antigravity, in `~/.gemini/config/plugins/llm-wiki/`. It needs `python3`. Quit and reopen Antigravity once afterward, so it finds the new plugin. Later updates reach new conversations on their own.

It's the counterpart of the Claude Code plugin:

- **A rule** that says where your wikis are and where the `wiki` command is.
- **A SessionStart hook** that runs `wiki start` for the open project and hands its output to the conversation.
- **Tool-call hooks** (`PreToolUse` and `PreInvocation`) that give Gemini the wikis' [reminders](using.md#reminders): a `before` reminder stops a matching call once, and an `on` reminder arrives as a system message just before its next step. They are scripts copied into the plugin's `hooks/` folder, which read what session start wrote to `~/.local/state/llm-wiki/reminders/`, so they need that folder readable from the hook. Each run adds a line to `~/.local/state/llm-wiki/agy-hooks.log` (or `llm-wiki-agy-hooks.log` in the temp folder when the state folder is refused). Antigravity's hook docs leave out exit codes, so every path prints a reply that lets the call go.
- **A second `PreInvocation` hook** that searches the wikis for the words of your last message and hands over the pages and notes that fit, once for each message.
- **The llm-wiki skill, your team skills,** and the slash commands as skills: `wiki-setup`, `wiki-status`, `wiki-save`, `wiki-compile`, `wiki-standup` and `wiki-tour`. Ask for one by name, or in your own words.

**Grants.** The same step offers Antigravity grants for what llm-wiki needs: read and write `~/wikis`, read the template, and run the `wiki` command. It writes them with full paths. Without them, Gemini asks before each file and command. `wiki permissions` prints them. It adds nothing else: grants for git, npm and the like are yours to choose.

**Its sandbox.** Antigravity has separate settings for files and for commands, and the second matters here:

- **Non-Workspace File Access** lets the agent's file tools read and write `~/wikis`. Set it to `allow`.
- **Terminal Sandbox** and the **Command Allowlist** govern the commands it runs, the `wiki` command among them. With the sandbox on, add it to the allowlist or approve it when asked, or it can't read or write `~/wikis`.
- Where you add a folder in these settings yourself, give its full path, such as `/Users/you/wikis` on a Mac or `/home/you/wikis` on Linux, as llm-wiki does for its own grants.

The agent captures notes with `wiki capture <wiki> <slug> --file <note>`, a command with no pipe or heredoc, which an approval can cover from then on.

**If you also use Google's Gemini CLI.** Gemini CLI and Antigravity both keep their settings in `~/.gemini`, so that folder alone doesn't show Antigravity is installed. `wiki setup` offers the Antigravity plugin only where Antigravity is: the `agy` command is on your `PATH`, or `~/.gemini` has Antigravity's own `antigravity` or `config` folder. Gemini CLI reads the session line from `~/.gemini/GEMINI.md`. Once the Antigravity plugin is in place, setup offers to remove that line, so Antigravity conversations don't get it twice. Where Gemini CLI is installed, the question's default is no and says why, because Gemini CLI still needs the line. Answer yes only if you don't use Gemini CLI.

**Check its work from its transcripts.** Antigravity keeps them at `~/.gemini/antigravity/brain/<conversation>/.system_generated/logs/transcript_full.jsonl`, so a Claude Code session can read what it ran and grade a run against the handbook.

### Cursor

**With the Claude Code plugin installed,** Cursor needs nothing more. It loads Claude Code's installed plugins from the same copy Claude Code runs, so each session gets the plugin's session-start hook. `wiki status` says when that copy is behind, and `wiki update` refreshes it.

**Without it,** `wiki setup cursor` sets up three things. It needs `python3`.

- **A sessionStart hook** in `~/.cursor/hooks.json`, Cursor's own hooks file, leaving any other hooks there alone. The hook runs `wiki start` for the open folder and hands its output to the session.
- **A line for Cursor's User Rules.** Setup prints it: paste it into Settings → Rules → User Rules, in place of any earlier wiki line. It tells the agent the hook already ran `start`.
- **The llm-wiki skill and your team skills,** linked into `~/.cursor/skills`, and the slash commands as skills: `wiki-setup`, `wiki-status`, `wiki-save`, `wiki-compile`, `wiki-standup` and `wiki-tour`.

**Installing the Claude Code plugin later switches Cursor over to it.** The hook in `~/.cursor/hooks.json` steps aside, so sessions don't get the brief twice. The User Rules line you pasted stays, and still says a hook in `~/.cursor/hooks.json` runs `start`. Remove it from Settings → Rules → User Rules. The skills in `~/.cursor/skills` are no longer kept current, and `wiki uninstall` takes them away.

**No reminder after compaction.** Cursor's preCompact reply reaches only you, not the model, so there's no capture reminder after compaction there.

**Its sandbox.** Cursor's sandbox blocks the pull and writes under `~/wikis` until a command runs with full permissions, which it asks for. `wiki sync` needs that approval to commit.

### Gemini CLI and other agents

`wiki claude --print` prints the session line. Put it in whatever file your agent loads at the start of every session. For Gemini CLI that is `~/.gemini/GEMINI.md`. Check your agent's docs for others.

The line tells the agent where your wikis are and how to run the `wiki` command. The handbooks name its commands (`wiki.sh capture`, `wiki.sh sync`, and others) without a path, and the line maps them to yours. An agent that can't find the command falls back to doing those steps by hand. The agent also needs to run commands in `~/wikis`, so allow that.

**Claude Code without the plugin:** `wiki setup` adds the line to `~/.claude/CLAUDE.md`. So does `wiki claude`.

Run `wiki claude` again after a template update changes the line, or paste the new `--print` output over the old line. It replaces its own line and leaves the rest of the file alone.

For tighter control, two alternatives:

- **Per project.** Add this to one project's own instruction file (`AGENTS.md`, `CLAUDE.md`, or similar):

  > This project's knowledge wiki is at `~/wikis/<repository-name>`. Read its AGENTS.md at session start and follow it.

- **Stricter, Claude Code only.** A sentence relies on the agent choosing to open the file. An import loads it every time. Put `@~/wikis/<repository-name>/AGENTS.md` on its own line in the project's `CLAUDE.md`. That costs roughly 2,900 tokens in every session.

### Sandboxed agents

Some agents run commands in a sandbox that blocks folders outside the open project. There, the `wiki` command stops with "can't write" or "can't read … allow ~/wikis there", and git fails if your git config includes another file, such as a work identity. Allow `~/wikis`, the clone if you have one, and your git config files (`~/.gitconfig` and any file it includes) in the agent's settings. Otherwise the agent asks you to approve each command outside the sandbox, and it may skip steps such as the session-start pull.

## Chat apps

A chat app can't run commands. It reaches your wikis through a small server on your machine, or reads a copy of them on GitHub.

### The Claude desktop app's Chat tab

The Chat tab can't read files or run commands, so it reaches your wikis through a small local server. On a Mac, in the Terminal app:

```bash
wiki setup chat
```

Run it in the Terminal app, not at a `claude` prompt or in the app's own Terminal panel. The app rewrites its config while it runs and would drop the entry, so setup waits for you to quit the app before it writes. It keeps everything else there, with a backup beside it.

Open the app again, then add the line setup prints to your personal preferences under Settings > Profile. Without it, Chat answers from its memory and past chats, even when those are out of date, and uses the tools only if you ask.

Chats then have tools to search and read your wikis, see what needs attention, create a wiki when you ask for one, and save notes, which it commits and pushes. A later session with file access compiles them. The server runs on your machine, and reads stay inside your wikis. It needs `python3`, or the compiled helper (`wiki helper fetch`).

An agent you've told to do it can run `wiki setup chat --yes`, which refuses while the app is open.

### Other MCP clients

Any client that starts local MCP servers can use the same server. `wiki mcp --print` prints the entry to add under `"mcpServers"` in the client's config, named `"llm-wiki"`:

```json
{
  "mcpServers": {
    "llm-wiki": {
      "command": "/path/to/wiki",
      "args": ["mcp"]
    }
  }
}
```

The `command` it prints is the full path of your `wiki` command. The server has eight tools:

| Tool | What it does |
|---|---|
| `wiki_start` | Pulls the wikis, and returns the index of the project's wiki and the shared wiki, with the agreements every session follows |
| `wiki_search` | Searches every wiki for a word: a topic, an identifier, an error string, a name |
| `wiki_list` | Lists the wikis: name, collection, page count, and the repositories each covers |
| `wiki_read` | Reads a file in a wiki, such as `wiki/conventions.md`. Defaults to `index.md` |
| `wiki_status` | What needs attention across the wikis, each item with its fix |
| `wiki_capture` | Saves a note in a wiki for a later session to compile, then commits and pushes that wiki |
| `wiki_new` | Creates a wiki, when you asked for one or agreed to one |
| `wiki_feedback` | Keeps one note about llm-wiki itself, for you to read. Nothing is sent anywhere |

### claude.ai

claude.ai can't start a local server, but if your collection is in a private GitHub repository, a Project can read it:

1. Check that **GitHub Integration** is connected under [Customize > Connectors](https://claude.ai/customize/connectors). Repository access isn't set there.
2. Create a Project and keep it private. In its project knowledge, which may be labeled **Context**, add from **GitHub** and paste your repository's URL.
3. If it says Claude can't access the repository, follow its **here** link to GitHub, choose **Only select repositories**, and pick your collection. Then paste the URL again.
4. Select what you want it to know, not the whole collection. A good start is the shared wiki's `index.md`, `wiki/conventions.md` and `wiki/concepts`, plus any project wikis you ask about.
5. Add this to the Project's instructions:

   > The context is my knowledge wiki: my current record of my rules and decisions. Check it before memory or past chats, trust it when they disagree, and cite the file's path.

Ask in a session inside the Project. It knows only the files you selected, and its copy goes stale until you select **Sync now**. It can read but not save notes, so capture from the Chat tab or an agent with file access.

### Microsoft 365 Copilot

Microsoft 365 Copilot can't reach your files or a local server, and personal plans don't work with this. A work or school account can read a wiki through a custom agent and GitHub's MCP server. Your tenant must allow custom apps: in Teams, **Apps > Manage your apps > Upload an app** should offer **Upload a custom app**.

**Before you start:**

- Put only what the agent should see in its own private repository, because it can read everything there. A collection that mixes work and personal wikis should be split first ([Work and personal collections](using.md#work-and-personal-collections)).
- Check that your company allows the content to pass through its tenant, and that it allows the GitHub App.
- You need `python3` and Node.js. Setup runs Microsoft's Agents Toolkit through `npx`, which downloads it.
- To find the repository's wikis by itself, setup needs `gh` signed in (`gh auth login`). Without it, name the wiki to start from with `--wiki`, such as `--wiki global`.

Then, in a terminal:

```bash
wiki setup microsoft-copilot --repo OWNER/REPO
```

It registers a read-only GitHub App, generates the agent with Microsoft's Agents Toolkit, and provisions it to your tenant. You do four things: select **Create GitHub App**, select **Install** and pick that repository alone, sign in to Microsoft 365, and sign in to GitHub in the first chat. If the automatic GitHub step fails, `--manual` has you register the app from a pre-filled link and paste its client ID and secret. `--help` lists the other options.

The agent starts from `global/index.md` if the repository has one, and opens another wiki's index only when a question is about that wiki. In one test with 20 indexes, reading them all first seemed to crowd out the page a first question was after. Naming several wikis with `--wiki` works the same way.

When you add a wiki, or a newer llm-wiki changes the agent's instructions, update it from the machine that made it, using the name you gave it:

```bash
wiki setup microsoft-copilot --update --name wiki
```

It keeps the same agent, app and sign-in. Start a new chat afterward, since one already open may keep the old instructions.

Start a chat from the agent itself, under **Agents** or **Plugins**: a regular new chat doesn't use it. Copilot shows the agent's name with `dev` on the end. In the Mac app, relaunch first. Ask something the wiki answers, then ask it to read a file from a private repository you didn't install the app on. It should fail.

It reads what was last pushed, so answers are as fresh as your last sync, and it can't save notes. The server URL offers only read tools, and the app's Contents permission is read-only. Don't swap in an OAuth App, as Microsoft's walkthrough does: its `repo` scope reaches every repository you can.

This has run end to end once, on 2026-11-03, with a test wiki: the agent read a private repository and cited the page, and got a 404 from another one. In the Mac app, the agent appeared after relaunching it.

### Other web agents

The same idea works wherever an agent has a GitHub connector that can read your private repository. Only claude.ai's and Microsoft 365 Copilot's have been tried.

### Sessions with no instruction file

For sessions that can reach your files but have no instruction file: zip the `skills/llm-wiki` folder, with the folder at the zip root, and add it under Customize > Skills. The skill finds wikis in the folders a conversation can reach.

## Check that it works

1. Tell the agent a decision and its reason. For example: "We're using Postgres, not SQLite, because we need concurrent writers."
2. The reply should end by naming a new file under `raw/`.
3. Run `wiki status`. The wiki is listed, and nothing is left waiting after the next pause.
4. Open a fresh session in the same repository and ask about the decision. It should answer and cite a page under `wiki/`.

If it doesn't, see [Troubleshooting](troubleshooting.md).

## A session that's already running

A session that is mid-task can join at any point.

1. Make sure it can reach `~/wikis`, and the clone if you have one.
2. Paste:

   > Run `wiki start` in this repository, read the AGENTS.md of the wiki it names, and follow it.

3. Then say "save this session". The agent writes what the session has established so far into the right wikis.

## Updates

```bash
wiki update
```

It pulls llm-wiki (with a clone, the clone; with the plugin, the plugin's copy), then hands over to the new version, which pulls, upgrades and pushes every wiki collection, asks about anything new or out of date on this machine, and says how to bring sessions that are already open up to date. `wiki status` says when there is something to do.

## Uninstall

```bash
wiki uninstall
```

It undoes what setup did on this machine and keeps your wikis. That includes the Codex plugin and its line in `~/.codex/AGENTS.md`, the Antigravity plugin and its grants to run `wiki`, the Cursor hook, the skills setup linked for each agent, and the Chat tab's server in the Claude app's config. Each file it changes is copied first, and llm-wiki's own settings are moved aside, not deleted. It asks before it changes anything. `wiki uninstall --dry-run` says what it would do, and does nothing.

It leaves what it didn't write, and says so:

- Your wikis.
- The clone, or the Claude Code plugin. Delete the clone's folder, or run `claude plugin uninstall llm-wiki@llm-wiki`.
- Antigravity's grants to read and write your wikis' folder, since the wikis stay.
- Lines you pasted yourself: Cursor's User Rules, an agent's instruction file such as `~/.gemini/GEMINI.md`.
- A Microsoft 365 Copilot agent, and a claude.ai Project. Remove them where you made them.

## Commands

The docs write commands as `wiki <command>`. With a clone and no link, run `./wiki.sh <command>` in the clone instead, or link it once so `wiki` works anywhere:

```bash
ln -s ~/dev/llm-wiki/wiki.sh ~/.local/bin/wiki
```

With the plugin, `wiki link` does that for you.
