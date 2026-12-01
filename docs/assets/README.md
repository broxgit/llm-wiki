# Assets for the docs

What the guides show, and how each one is made. Nothing here is a guide of its own.

| File | What it is | How it is made |
| --- | --- | --- |
| `loop.md` | Diagram: how a wiki learns, from a note to a page to the next session. | Mermaid, in the file. GitHub draws it. |
| `hub.md` | Diagram: many agents and apps, one collection of wikis. | Mermaid, in the file. GitHub draws it. |
| `status-find.gif` | What's in my wikis: `wiki status`, then `wiki find invoice` across every wiki. | `scripts/demos/build.sh status-find` |
| `standup-report.gif` | What did I do: `wiki standup`, then `wiki report`, the weekly look. | `scripts/demos/build.sh standup-report` |
| `open-stale.gif` | What's waiting: `wiki open`, then `wiki stale`. | `scripts/demos/build.sh open-stale` |
| `obsidian-vault.png` | The wikis as an Obsidian vault. | By hand: see below. |

The GIFs were rendered with [vhs](https://github.com/charmbracelet/vhs) 0.12.1, 1420 pixels wide at 15 frames a second, each under 400 KB. Link an image from a guide only once its file is committed, or the link check in `tests/smoke.sh` fails: the Obsidian screenshot isn't yet.

## The demos

Each demo shows only commands a person types to get something back, never the ones an agent runs for them, such as `wiki capture`. How a note becomes a page is the agent's work, and the loop diagram tells that story.

Each tape in `scripts/demos/` types real `wiki` commands in a sandbox of its own: the tour's made-up wikis and code at `~/wikis` and `~/code`, in a temp folder, with the prompt `$ `. `scripts/demos/fixtures.sh` adds a made-up week of work on top, so `standup`, `report` and `open` have something to say: journal lines, two notes, two open items, an uncommitted change, and four Claude Code session transcripts for the report's tokens and page reads. `scripts/demos/settings.tape` sets the width, font, speed and theme for all of them, and each tape its own height. No line may wrap mid-word: `wiki report`'s prose runs to nearly 300 characters, so its tape folds it at spaces.

`scripts/demos/build.sh --sandbox <folder>` builds one sandbox and keeps it, to try a command in before it goes in a tape.

- `scripts/demos/build.sh` renders every tape into this folder. Name tapes to render only those.
- `scripts/demos/build.sh --dry-run` needs no `vhs`. It runs each tape's commands at a pseudo-terminal in a fresh sandbox, checks that each prints what the tape waits for, and fails if anything on screen names this machine's user, home folder, git email, or the temp folder. Add `--show` to see what each would show.

Run the dry run after changing a command a tape types. Render again when what it prints changes, and check each GIF stays under about 1 MB: `build.sh` warns when one doesn't.

## Recording an agent's answers

Demos of asking the agent replay answers recorded once from a real Claude Code session. `scripts/demos/record.sh` records them into `scripts/demos/transcripts/`. It needs a signed-in `claude`, so a person runs it in their own terminal, never `build.sh` or the tests. Each transcript starts with the date, the model and the exact command.

The agent gets a Claude Code folder of its own (`CLAUDE_CONFIG_DIR`), so your CLAUDE.md, memory, settings and plugins stay out. It also gets this checkout as its only plugin, the sandbox's wikis, and read tools plus the `wiki` command. The first run asks you to sign in once in that folder, with the command to type. The sandbox is settled first: every note compiled, and `wiki` on the PATH is the plugin's own command, as on a machine set up with the plugin. That command keeps your real HOME, which `claude` needs to sign in, so nothing in the sandbox may lean on HOME: its `links.md` lines name the sandbox's full path instead of `~`, and its tips are muted, since some read `~/.claude`. Before asking anything, it runs `wiki start`, `wiki status` and the session hook twice, once with your HOME and once with the sandbox as HOME, and stops on any difference: something your HOME brought in, whatever it is called. It doesn't save an answer when a tool call was refused (it prints each refused command), or when the answer says something couldn't run or offers to set `wiki` up. Afterwards it refuses to save an answer that holds your home folder, user name, git email, this checkout's path or one of your own wikis' names. `--dry-run` builds and checks the sandbox and prints the commands without asking.

## The Obsidian screenshot

Nobody has taken it yet. To take it without any real vault on screen:

1. Build a sandbox: `wiki tour --dir /tmp/obsidian-shot`, then `/tmp/obsidian-shot/wiki obsidian --no-open` and `/tmp/obsidian-shot/wiki obsidian --plugin`.
2. Drop a note into `/tmp/obsidian-shot/wikis/inbox/`, such as `acme-call.md` with one line: "Acme wants retries capped at 5 for their endpoint."
3. Open Obsidian where it lists none of your own vaults, such as in a separate user account, and open `/tmp/obsidian-shot/wikis` as a vault. Turn community plugins on there, for the llm-wiki plugin.
4. Show, in one window about 1400 by 900: the file tree with `billing`, `global`, `harbor-api` and `inbox` open far enough to see `harbor-api/wiki/decisions/postgres-queue.md`; that page open in reading view, with its frontmatter dates visible; and the command palette typed to `llm-wiki`, listing the plugin's commands.
5. Check nothing personal is on screen: the window title, the vault switcher and the status bar name only the sandbox. Save it as `docs/assets/obsidian-vault.png`, under about 500 KB.
