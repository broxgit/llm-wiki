# Diagram: how a wiki learns

The loop every wiki runs, in plain words. The source of the diagram is the block below: GitHub draws it, in its light and dark themes. Paste the whole fenced block where it goes.

Checked against `template/AGENTS.md` (when to save a note, when to compile, what session start reads) and `docs/architecture.md` ("How knowledge moves").

```mermaid
flowchart TB
    work["<b>You work with your agent</b>"]
    note["<b>A note is saved in raw/</b><br/>a decision, a fix, a finding"]
    inbox["<b>A note you type yourself</b><br/>in inbox/, taken in when a session starts"]
    page["<b>At the next pause, notes become pages</b><br/>in wiki/"]
    index["<b>Each page gets one line in index.md</b><br/>the short list of pages"]
    read["<b>The next session reads index.md</b><br/>and opens only the pages it needs"]
    work --> note
    inbox --> note
    note --> page
    page --> index
    index --> read
    read --> work
```
