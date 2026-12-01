# Assets for the docs

What the guides show, and how each one is made. Nothing here is a guide of its own.

| File | What it is | How it is made |
| --- | --- | --- |
| `loop.md` | Diagram: how a wiki learns, from a note to a page to the next session. | Mermaid, in the file. GitHub draws it. |
| `hub.md` | Diagram: many agents and apps, one collection of wikis. | Mermaid, in the file. GitHub draws it. |
| `capture-compile.gif` | A note saved, found while it waits, then found again as a page. | `scripts/demos/build.sh capture-compile` |
| `status-find.gif` | `wiki status`, then `wiki find` across every wiki. | `scripts/demos/build.sh status-find` |
| `tour-opening.gif` | `wiki tour`, and how the tour opens. | `scripts/demos/build.sh tour-opening` |
| `obsidian-vault.png` | The wikis as an Obsidian vault. | By hand: see below. |

The GIFs were rendered with [vhs](https://github.com/charmbracelet/vhs) 0.12.1, 1320 by 620 at 15 frames a second, each under 200 KB. Link an image from a guide only once its file is committed, or the link check in `tests/smoke.sh` fails: the Obsidian screenshot isn't yet.

## The demos

Each tape in `scripts/demos/` types real `wiki` commands in a sandbox of its own: the tour's made-up wikis and code at `~/wikis` and `~/code`, in a temp folder, with the prompt `$ `. `scripts/demos/settings.tape` sets the size, font, speed and theme for all of them.

- `scripts/demos/build.sh` renders every tape into this folder. Name tapes to render only those.
- `scripts/demos/build.sh --dry-run` needs no `vhs`. It runs each tape's commands at a pseudo-terminal in a fresh sandbox, checks that each prints what the tape waits for, and fails if anything on screen names this machine's user, home folder, git email, or the temp folder. Add `--show` to see what each would show.

Run the dry run after changing a command a tape types. Render again when what it prints changes, and check each GIF stays under about 1 MB: `build.sh` warns when one doesn't.

## The Obsidian screenshot

Nobody has taken it yet. To take it without any real vault on screen:

1. Build a sandbox: `wiki tour --dir /tmp/obsidian-shot`, then `/tmp/obsidian-shot/wiki obsidian --no-open` and `/tmp/obsidian-shot/wiki obsidian --plugin`.
2. Drop a note into `/tmp/obsidian-shot/wikis/inbox/`, such as `acme-call.md` with one line: "Acme wants retries capped at 5 for their endpoint."
3. Open Obsidian where it lists none of your own vaults, such as in a separate user account, and open `/tmp/obsidian-shot/wikis` as a vault. Turn community plugins on there, for the llm-wiki plugin.
4. Show, in one window about 1400 by 900: the file tree with `billing`, `global`, `harbor-api` and `inbox` open far enough to see `harbor-api/wiki/decisions/postgres-queue.md`; that page open in reading view, with its frontmatter dates visible; and the command palette typed to `llm-wiki`, listing the plugin's commands.
5. Check nothing personal is on screen: the window title, the vault switcher and the status bar name only the sandbox. Save it as `docs/assets/obsidian-vault.png`, under about 500 KB.
