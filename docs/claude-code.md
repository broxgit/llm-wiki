# Set up with Claude Code

About five minutes. This guide is for Claude Code anywhere it runs on your machine: in a terminal, in the Claude desktop app's **Code** tab, or in an IDE. They share one setup, so installing once covers all of them.

The desktop app's **Chat** tab and claude.ai on the web are not Claude Code and don't run plugins. For those, use [Set up with another agent](other-agents.md).

## Install

1. **Install the plugin.** In a terminal:

   ```bash
   claude plugin marketplace add broxgit/llm-wiki
   claude plugin install llm-wiki@llm-wiki
   ```

   In a Claude Code session in a terminal, `/plugin` does the same from a menu.

2. **Start a new Claude Code session**: run `claude` in any folder, or open a new session in the desktop app's Code tab. The plugin sets up its `wiki` command as the session starts. If the desktop app doesn't pick up the plugin, quit and reopen it.

3. **Set it up.** Pick one way. Both ask the same questions, and you can run either again later.

   - **In the chat, the easier way.** In that session, type:

     ```
     /llm-wiki:setup
     ```

     Claude explains what llm-wiki is, creates your wikis folder, `~/wikis`, and makes `wiki` a command you can type in a terminal. Then it asks about each setting, with choices to pick from. Claude Code may ask before Claude first touches `~/wikis`: allow it.

     A few steps ask their own questions in a terminal, so Claude gives you the command to run there: keeping a history of your wikis with git, the allow rules below, and tab completion. Afterwards, run this once in a terminal to turn on auto-update, which Claude Code leaves off for marketplaces outside Anthropic's own:

     ```bash
     wiki setup plugin
     ```

   - **In a terminal, all in one go.** Run:

     ```bash
     ~/.claude/plugins/data/llm-wiki-llm-wiki/bin/wiki setup
     ```

     It asks one question at a time, and Enter takes the suggested answer. If it says it added `~/.local/bin` to your `PATH`, open a new terminal before typing `wiki`.

   Either way, setup:
   - makes `wiki` a command in every terminal, so from now on you type just `wiki`
   - turns on auto-update for the plugin
   - creates your wiki collection in `~/wikis`, with a shared wiki, `~/wikis/global`
   - offers to keep a history of your wikis with git, and a private copy on a service such as GitHub. If an app such as Obsidian Sync or iCloud carries the folder instead, see [llm-wiki in Obsidian](obsidian.md) first
   - offers [gitleaks](https://github.com/gitleaks/gitleaks), which stops agents from committing a secret. With Homebrew, it installs it for you. Without Homebrew, it says where to get it
   - offers allow rules so sessions can run the wiki commands that write, `wiki sync` among them, without stopping to ask. Agents commit and push the wikis themselves, and Claude Code asks before a push, which a session can't approve for itself
   - removes the wiki line from `~/.claude/CLAUDE.md` if an older version of this template put it there
   - turns on tab completion for `wiki` in zsh or bash
   - walks through the [work journal](using.md#work-journal-and-standups), and the optional [extensions](extensions.md)

4. **Start one more new session.** A session started before your wikis existed has no wiki loaded.

Joining a team that already has a shared collection? Do [Teams](teams.md#join-a-shared-collection) before step 3.

## Moving from the old setup

Set up before the plugin existed, with a clone of this repository and a line in `~/.claude/CLAUDE.md`? One script does the steps above and tidies up. In the old clone:

```bash
git pull
./scripts/migrate-to-plugin.sh
```

It syncs your collection, installs gitleaks and the plugin, turns on auto-update, removes the old line, sets up the `wiki` command, upgrades your wikis, and asks before committing or pushing. It backs up each file it changes, and it's safe to run again.

## Check that it works

1. In a new session, ask: "What does your llm-wiki session context say?" Claude should quote a few lines naming the wiki for the folder you're in. If it has never heard of it, the plugin didn't load. See [Troubleshooting](troubleshooting.md#claude-code-and-setup).
2. Tell Claude a decision and its reason. For example: "We're using Postgres, not SQLite, because we need concurrent writers." The reply should end by naming a new file under `raw/`.
3. Open a fresh session in the same folder and ask about the decision. It should answer and cite a page under `wiki/`.

To see the rest of what it can do, run `/llm-wiki:tour`. It uses a made-up project, so your wikis aren't touched.

## What the plugin does

- **Points every session at the right wiki.** At session start, and again after `/clear` or compaction, it finds the wiki for the repository you're in and tells Claude to read its handbook first. Outside a repository, or in one with no wiki yet, it uses the shared wiki. The repository's own wiki appears the first time Claude has something to file there.
- **Hands Claude the pages that fit each message.** When you send a message, it searches your wikis for its words and gives Claude the pages and notes that match.
- **Reminds Claude of your rules when they apply.** Lines under `## Reminders` in a wiki's conventions reach Claude at the tool call they apply to, not only at session start. See [Reminders](using.md#reminders).
- **Gives Claude the skill** for finding, using and creating wikis.
- **Adds commands:**

  | Command | What it does |
  |---|---|
  | `/llm-wiki:setup [section]` | Walk through setup in the chat, or one part of it, such as `journal` or `jira` |
  | `/llm-wiki:status` | What needs attention across your wikis |
  | `/llm-wiki:save [focus]` | Save what this session established, then compile |
  | `/llm-wiki:compile [wiki]` | Turn waiting notes into pages now |
  | `/llm-wiki:standup [options]` | Your standup, from commits, journal and notes |
  | `/llm-wiki:tour [topic]` | A hands-on tour of the features, on a made-up project |

- **Links team skills.** Skills your team keeps in the wikis show up in Claude Code without anyone installing them. See [Team skills](using.md#team-skills).
- **Offers to start an empty wiki from the repository's own docs**, with [`wiki seed`](using.md#start-a-wiki-from-a-repositorys-docs).
- **Offers a weekly report**: tokens per project, what the wikis gained, and what's waiting on you. See [Weekly report](using.md#weekly-report).
- **Suggests features you haven't tried**, one at most per session, when your own wikis show a reason. See [Tips](using.md#tips).
- **Saves before forgetting.** Right after the conversation is compacted, it asks Claude to capture anything in the summary that the wiki doesn't hold yet.
- **Keeps the `wiki` command current.** The plugin's files move to a new folder with every update. The `wiki` command lives in a folder that doesn't move, and each session points it at the newest version.
- **Fetches a compiled helper** in the background at session start, which makes some commands faster. It is checked against the list this version ships before it runs. Without it, every command still works, only slower. `wiki helper auto off` stops the download.

After that, you mostly don't do anything. [Using it](using.md) covers what Claude does on its own and what you can ask for.

## Updates

Every change pushed to this repository is a new version. To take one now, in a terminal:

```bash
wiki update
```

It updates the plugin, fetches the compiled helper for the new version, pulls, upgrades and pushes every wiki collection, asks about any new settings, shows what's new, and says what's left: restart the Claude app (and Antigravity), and how to bring sessions that are already open up to date. Otherwise:

- **With auto-update on**, Claude Code fetches updates in the background.
- **Without it**, run `claude plugin marketplace update llm-wiki`, then `claude plugin update llm-wiki@llm-wiki`.
- **The `wiki` command** uses a new version as soon as it's installed. Sessions pick it up when they start: start a new one, or run `/reload-plugins` in a terminal session.
- **When an update changes the handbook**, the next session brings your wikis up to it: it pulls, runs `wiki upgrade --all`, commits and pushes, then tells you what changed. Nothing for you to do.
- **When an update adds a setting**, `wiki status` says so. Run `wiki setup --new` to answer just the new ones, or `/llm-wiki:setup` in a session.

`claude plugin list` shows the installed version, which is the commit it came from. `wiki news` shows what changed for you.

## A session that's already running

Sessions started before you installed the plugin don't have it. Say "save this session" in the old one first so nothing is lost, then start a new one.

## Uninstall

In a terminal, undo what setup did on this machine, then remove the plugin:

```bash
wiki uninstall
claude plugin uninstall llm-wiki@llm-wiki
```

`wiki uninstall` asks before it changes anything, and `wiki uninstall --dry-run` only says what it would do. It takes away the background job, the `wiki` command's link, the tab completion line in your shell's startup file, the allow rules for wiki commands in `~/.claude/settings.json`, and the links to your wikis' skills. It moves llm-wiki's own settings to `~/llm-wiki-removed-<time>`, so nothing you set is lost: delete that folder when you are sure.

It also takes out what setup put into other agents: the Codex plugin (by asking Codex to remove it, then moving its folder aside), the Antigravity plugin and the grants for the wiki command, the Cursor hook, the wiki skills in their skills folders, and the connector in the Claude app's settings. Each file it changes there is copied first, and only llm-wiki's entries are taken out.

Your wikis stay as they are. It lists what else it leaves and what to do about each: a token in your keychain, a line about the wiki in a project's own instructions, Antigravity's grants to read your wikis' folder, a settings file that is a link to one kept somewhere else, and a folder with the plugin's name that setup didn't make.

To start again from nothing and keep your wikis, run `wiki setup --fresh`: it does the same, then walks through setup as if for the first time.
