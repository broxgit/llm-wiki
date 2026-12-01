# Teams

A team shares one collection: one git repository holding a wiki per project, so what one person's agent learns about a service, every other person's agent can find. Each person still sets up their own machine. The same steps work for one person with two machines.

A shared collection needs git and a git host, such as GitHub or GitLab, that everyone can push to.

## Start a shared collection

One person does this once.

1. Make `~/wikis` a git repository. Run `wiki setup` and say yes to keeping a history with git, or run `wiki init --git` for no questions.
2. Create an empty private repository for it on your git host. Add it as the remote when `wiki setup git` asks, or run `git -C ~/wikis remote add origin <url>`.
3. Push: `git -C ~/wikis push -u origin HEAD`.

Keep work and personal knowledge apart. A team collection holds work only. For personal notes, keep a second collection, and let llm-wiki pick the right one for each repository: see [Work and personal collections](using.md#work-and-personal-collections).

## Join a shared collection

Everyone else, on each machine.

**If you don't have `~/wikis` yet:**

1. Clone the collection: `git clone <url> ~/wikis`.
2. Follow your setup guide, [Claude Code](claude-code.md) or [another agent](other-agents.md). Setup finds the cloned collection and asks only about this machine: commit email, SSH key, the journal.

**If you already have `~/wikis` of your own**, keep it, and add the team's as a second collection:

1. Clone it beside yours: `git clone <url> ~/wikis-work`.
2. Run `wiki setup collections`. Name it `work`, give its folder, `~/wikis-work`, and rules that pick the repositories that belong to it: a folder such as `~/dev/work/*`, or a remote such as `*github.com/acme/*`.
3. Run `wiki setup git --collection work` to set this machine's commit email and SSH key for it.

From then on, a session in one of those repositories uses the team's wikis, and every other session uses yours.

## Offer the plugin in a repository

To have Claude Code offer the plugin to everyone who works in a repository, commit this to that repository's `.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "llm-wiki": {
      "source": { "source": "github", "repo": "broxgit/llm-wiki" },
      "autoUpdate": true
    }
  },
  "enabledPlugins": { "llm-wiki@llm-wiki": true }
}
```

Each person who opens the repository and trusts the folder is asked to install it, with auto-update already on. They still set up once per machine: `/llm-wiki:setup` in a new session does it in the chat. Installing it for everyone with no prompt takes admin-managed settings.

## How sharing works

- **Agents sync on their own.** They pull before writing, commit after compiling, and push, touching only the wiki folders they changed.
- **Merges mostly take care of themselves.** Each wiki's `.gitattributes` has git keep both sides' lines in `index.md` and `log.md`, the two files every compile touches. A conflict inside a page stops the agent, and it asks you.
- **Secrets are blocked.** A pre-commit hook runs [gitleaks](https://github.com/gitleaks/gitleaks) on every commit to the collection and refuses one that holds a key, token or password. The agent then redacts it and tells you. Everyone needs gitleaks installed: on a Mac, `brew install gitleaks`. On Linux, use your package manager if it has gitleaks, or a release from its GitHub page. Without it, commits go through with a warning, and `wiki status` says they aren't scanned.
- **Skills are shared.** A skill in a wiki's `skills/` folder reaches everyone who syncs the collection. See [Team skills](using.md#team-skills).
- **Some things stay on each machine:** the journal, `delegation.md`, and your setup answers. The journal is shared only if you set it to be committed.
- **Handbook versions.** When one person upgrades the shared wikis to a newer handbook, `wiki status` tells everyone else their copy of llm-wiki is behind, and `wiki update` brings it up to date. Plugin users with auto-update get the new version on their own.

## Things to agree on

- **What goes in.** Work knowledge only, nothing about people that you wouldn't say in standup, and no customer data. The agent never stores secrets, and the scan backs that up.
- **Who reviews.** Agents push straight to the collection's default branch. There's no review step yet; it's on the roadmap. If your team needs one before changes land, hold off on a shared collection for now.
- **Wiki names.** A wiki is named after its repository, so two repositories with the same name in different orgs share one wiki. The tool can't tell them apart yet. If that happens, keep their knowledge on separate pages inside that wiki.
