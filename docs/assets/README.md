# Assets for the docs

What the guides show, and how each one is made. Nothing here is a guide of its own.

| File | What it is | How it is made |
| --- | --- | --- |
| `loop.md` | Diagram: how a wiki learns, from a note to a page to the next session. | Mermaid, in the file. GitHub draws it. |
| `hub.md` | Diagram: many agents and apps, one collection of wikis. | Mermaid, in the file. GitHub draws it. |
| `status-find.gif` | What's in my wikis: `wiki status`, then `wiki find invoice` across every wiki. | `scripts/demos/build.sh status-find` |
| `open-stale.gif` | What's waiting: `wiki open`, then `wiki stale`. | `scripts/demos/build.sh open-stale` |
| `chat-standup.gif` | Asking the agent "Give me today's stand-up update", and its answer. | `scripts/demos/build.sh chat-standup`, replaying `scripts/demos/transcripts/standup.txt` |
| `chat-open.gif` | Asking the agent "What are my open tasks?", and its answer. | `scripts/demos/build.sh chat-open`, replaying `transcripts/open.txt` |
| `chat-why.gif` | Asking the agent "Why is the delivery queue in Postgres and not Redis?", and its answer from the wiki. | `scripts/demos/build.sh chat-why`, replaying `transcripts/why.txt` |
| `obsidian-vault.png` | The wikis as an Obsidian vault. | By hand: see below. |

The GIFs were rendered with [vhs](https://github.com/charmbracelet/vhs) 0.12.1, 1420 pixels wide at 15 frames a second, each under 150 KB and 12 seconds. Link an image from a guide only once its file is committed, or the link check in `tests/smoke.sh` fails: the Obsidian screenshot isn't yet.

## The demos

There are two kinds. The typed-command demos show commands a person types to get something back, never ones an agent runs for them, such as `wiki capture`. The chat demos show what asking the agent looks like. How a note becomes a page is the agent's own work, and the loop diagram tells that story.

Each tape in `scripts/demos/` runs in a sandbox of its own: the tour's made-up wikis and code at `~/wikis` and `~/code`, in a temp folder, with the prompt `$ `. `scripts/demos/fixtures.sh` adds a made-up week of work on top, so `open` and the answers have something to say: journal lines, two notes, two open items, an uncommitted change, and four Claude Code session transcripts for `wiki report`. `scripts/demos/settings.tape` sets the width, font, speed and theme for all of them, and each tape its own height. No line may wrap mid-word.

The chat demos replay answers recorded once from a real Claude Code session: they never call an agent. In each, `scripts/demos/chat.py` shows a caption, "Recorded from a real Claude Code session (sonnet), replayed", and a `>` prompt. The tape types the question there, and `chat.py` checks it is the recorded one, word for word. Then it prints the recorded answer from its start, with bold as bold and code in a colour, and wraps it at word boundaries. Where a tape stops partway (`--keep N` paragraphs), it stops at a paragraph and says the answer goes on. The words shown are the agent's, unchanged, and the transcript files are kept whole.

- `scripts/demos/build.sh` renders every tape into this folder. Name tapes to render only those.
- `scripts/demos/build.sh --dry-run` needs no `vhs`. It runs each tape at a pseudo-terminal in a fresh sandbox, a chat tape's question going to `chat.py`. It checks that each prints what the tape waits for, and fails if anything on screen names this machine's user, home folder, git email, or the temp folder. Add `--show` to see what each would show.
- `scripts/demos/build.sh --sandbox <folder>` builds one sandbox and keeps it, to try a command in before it goes in a tape.

Run the dry run after changing a command a tape types. Render again when what it prints changes, and check each GIF stays under about 1 MB: `build.sh` warns when one doesn't.

## Recording an agent's answers

`scripts/demos/record.sh` records the chat demos' answers into `scripts/demos/transcripts/`, asking a real headless Claude Code agent each question once. A person runs it in their own terminal, never `build.sh` or the tests. To record again:

1. In your own terminal, not an agent's, make a sign-in token: `claude setup-token`. It opens your browser, then prints a token that lasts a year.
2. Export it in the same terminal: `export CLAUDE_CODE_OAUTH_TOKEN=<the token>`.
3. Run `scripts/demos/record.sh`, or `scripts/demos/record.sh standup` for one question. Each answer lands in `scripts/demos/transcripts/`, with a header giving the date, the model and the exact command.
4. Render the chat tapes again with `scripts/demos/build.sh chat-standup chat-open chat-why`, and check where each `--keep` cuts.

The sandbox must sit outside your home folder: the script builds it under `$TMPDIR` and stops if any folder above it holds Claude Code instructions.

The agent runs with a sandbox as its HOME, built fresh in a temp folder for each run and removed after, in a cleared environment. The sandbox is never under your home folder: Claude Code reads a CLAUDE.md in every folder above the one it starts in, so the run stops if any folder above the agent's working folder holds one (or a `CLAUDE.local.md`, `AGENTS.md` or `.claude`), and claude runs with `CLAUDE_CODE_DISABLE_CLAUDE_MDS=1` besides. So its session hooks and every command it runs see the sandbox's wikis and nothing of yours under `~`. It gets a Claude Code folder of its own (`CLAUDE_CONFIG_DIR`, inside the sandbox), so your CLAUDE.md, memory, settings and plugins stay out. Its only plugin is this checkout. It reads only in its working folders, the sandbox's code and wikis, and its one command is `wiki`. No file in the sandbox may name this checkout or your home folder: the tour's own command and marker, which do, are taken out. The sandbox is settled: every note compiled, and `wiki` on the PATH is the plugin's own command, as on a machine set up with the plugin. It signs in with a token you make once in your own terminal with `claude setup-token` and export as `CLAUDE_CODE_OAUTH_TOKEN`: the script says how when it's missing. Only the claude process gets the token, with `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1` so its hooks and commands don't, and an output that holds it is never saved or shown. Before asking anything, it runs `wiki start`, `wiki status` and the session hook in the agent's environment and in a bare one, and stops on any difference. It doesn't save an answer when a tool call was refused (it prints each refused command), when the answer says something couldn't run or offers to set `wiki` up, or when it holds your home folder, user name, git email, this checkout's path or one of your own wikis' names. `--dry-run` builds and checks the sandbox and prints the commands without asking.

## The Obsidian screenshot

Nobody has taken it yet. To take it without any real vault on screen:

1. Build a sandbox: `wiki tour --dir /tmp/obsidian-shot`, then `/tmp/obsidian-shot/wiki obsidian --no-open` and `/tmp/obsidian-shot/wiki obsidian --plugin`.
2. Drop a note into `/tmp/obsidian-shot/wikis/inbox/`, such as `acme-call.md` with one line: "Acme wants retries capped at 5 for their endpoint."
3. Open Obsidian where it lists none of your own vaults, such as in a separate user account, and open `/tmp/obsidian-shot/wikis` as a vault. Turn community plugins on there, for the llm-wiki plugin.
4. Show, in one window about 1400 by 900: the file tree with `billing`, `global`, `harbor-api` and `inbox` open far enough to see `harbor-api/wiki/decisions/postgres-queue.md`; that page open in reading view, with its frontmatter dates visible; and the command palette typed to `llm-wiki`, listing the plugin's commands.
5. Check nothing personal is on screen: the window title, the vault switcher and the status bar name only the sandbox. Save it as `docs/assets/obsidian-vault.png`, under about 500 KB.
