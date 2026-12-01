# Diagram: many agents, one collection

Every agent and app reads the same folder of wikis. The source of the diagram is the block below: GitHub draws it, in its light and dark themes. Paste the whole fenced block where it goes.

Checked against `docs/other-agents.md` (which agents read and write, the Chat tab's local server, the read-only GitHub connectors), `docs/obsidian.md`, `docs/teams.md` and `wiki.sh` (`setup codex`, `setup cursor`, `setup antigravity`, `setup chat`, `history`).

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
