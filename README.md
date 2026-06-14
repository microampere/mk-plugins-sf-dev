# mk-tools — Claude Code plugin marketplace

This repository is a [Claude Code plugin marketplace](https://code.claude.com/docs/en/plugin-marketplaces).
It currently ships one plugin:

- **[mk-boot](plugins/mk-boot/)** — Salesforce client onboarding toolkit.

More plugins can be added under `plugins/` later and listed in
[`.claude-plugin/marketplace.json`](.claude-plugin/marketplace.json); installing one does not pull in the others.

---

## mk-boot

Spin up a new Salesforce client engagement from an empty folder in one pass: scaffold or clone the SF
project, authenticate the `sf` CLI to the client's org(s), create/clone the GitHub repo, and wire up Jira
(Atlassian MCP) and (optionally) NotebookLM — without re-doing the same manual setup for every client.

**Built for:** Windows + PowerShell + Claude Code. The mechanical work lives in deterministic PowerShell
scripts; the model's job is orchestration (what to ask, in what order, how to handle errors).

### Install (per developer, once)

```text
/plugin marketplace add microampere/mk-plugins-sf-dev
/plugin install mk-boot@mk-tools
```

- `mk-tools` is the marketplace name (from `marketplace.json`); `mk-boot` is the plugin; `mk-plugins-sf-dev` is the repo.
- Install at **user scope** (the default) so it's available in every new folder with zero per-project setup.
- Update later with `/plugin marketplace update` (see [Versioning](#versioning)).

> The `author` (`plugin.json`) and `owner` (`marketplace.json`) are set to `microampere` — change them to a
> real name/team label if you prefer.

### Prerequisites (not installed by the plugin)

| Tool | Used for | Notes |
|---|---|---|
| [`sf` CLI](https://developer.salesforce.com/tools/salesforcecli) | SF project scaffold + org login | Modern `sf` only — never `sfdx` |
| [`gh` CLI](https://cli.github.com/) | GitHub clone / create / push | Must be authenticated: `gh auth login` |
| `git` | repo init/commit | Set `user.name` / `user.email` |
| `claude` CLI | registering MCP servers | Comes with Claude Code |
| Node.js ≥ 18 (`npx`) | NotebookLM MCP server | Only if you use NotebookLM |

The skills detect missing tools and print install/auth instructions instead of failing obscurely.

### Usage

Create the project folder, `cd` in, run `claude`, then:

```text
/mk-boot:new-client          Full onboarding (launches the client-onboarding agent)
/mk-boot:setup-sf            Scaffold a project and/or authenticate an org (add UAT/prod anytime)
/mk-boot:setup-github        Clone an existing repo, or create+push a new private repo
/mk-boot:setup-jira          Capture Jira creds + register the Atlassian MCP
/mk-boot:setup-notebooklm    Register a NotebookLM MCP (optional)
```

Each `setup-*` command is safe to run on its own in a folder that already has a `.client-config.json`:
it reads existing state and only fills in what's missing or requested.

#### Walkthrough — new client, from scratch

```text
PS> mkdir c:\workspace\acmecorp-sf ; cd c:\workspace\acmecorp-sf
PS> claude
> /mk-boot:new-client
    Client: AcmeCorp · repo exists? No
    → sf-project-scaffold → github-create-push (private)
    → sf org login web, alias "acmecorp-dev", default
    → Jira: capture creds → register Atlassian MCP
    → NotebookLM: register MCP (reminder: one-time Google login)
    → summary printed; .client-config.json + .gitignore written
```

#### Walkthrough — add a UAT org mid-engagement

```text
PS> cd c:\workspace\acmecorp-sf ; claude
> /mk-boot:setup-sf
    add another org? Yes · environment "uat"
    → sf-org-login → alias "acmecorp-uat" (not default)
    → .client-config.json now lists two orgs
```

### What gets written to the client folder

- **`.client-config.json`** — the running record of the engagement (client, orgs, GitHub, Jira, NotebookLM).
  **Plaintext, local-only, gitignored, never committed.** Schema: see
  [`plugins/mk-boot/skills/client-config-write/SKILL.md`](plugins/mk-boot/skills/client-config-write/SKILL.md).
- **`.gitignore`** — created/updated to ignore `.client-config.json` (and SF artifacts on the create-push path).
- The SFDX project (on the scaffold path) or the cloned repo.

MCP servers (Jira, NotebookLM) are registered at **`local` scope** — stored in `~/.claude.json` keyed to the
project path, so each client's connection (and the Jira token in its header) is **per-project and stays out
of the repo**. (`project` scope would write the token into a committable `.mcp.json`; we deliberately avoid that.)

### Architecture

```
plugins/mk-boot/
├── .claude-plugin/plugin.json     plugin manifest
├── scripts/mkboot-lib.ps1         shared helpers (config I/O, .gitignore, CLI checks) — dot-sourced by skills
├── skills/<name>/
│   ├── SKILL.md                   thin trigger: when to use + how to run the script
│   └── scripts/<name>.ps1         all the real logic (deterministic, PS 5.1-compatible)
├── agents/client-onboarding.md    the orchestrator (question flow, branching, error handling)
└── commands/*.md                  5 slash-command entry points
```

Design split: **skills** are the reusable unit (one job each), the **agent** is the orchestration unit,
**commands** are the user-facing entry points. SKILL.md files stay thin on purpose — every CLI call,
file write, and JSON merge happens in PowerShell so runs are reproducible. Cross-script calls (e.g. a skill
recording its result via `write-config.ps1`) go through a child `powershell` process so a callee's `exit`
can't terminate its caller.

The full design rationale is in [`mk-boot-design.md`](mk-boot-design.md).

### Versioning

`plugin.json` intentionally has **no `version` field**, so Claude Code uses the git commit SHA as the
version and every push is picked up by `/plugin marketplace update` — the frictionless choice for an
internal, actively-developed plugin. To switch to explicit release pinning, add `"version": "x.y.z"` to
`plugins/mk-boot/.claude-plugin/plugin.json` and bump it on every release.

### Maintenance: things to verify over time

These move independently of this plugin; each is isolated to one place for easy updates:

- **Atlassian MCP endpoint/auth** — `https://mcp.atlassian.com/v1/mcp`, Basic auth. Single variable at the
  top of `skills/jira-mcp-register/scripts/register-jira-mcp.ps1`.
- **NotebookLM fork** — defaults to `@roomi-fields/notebooklm-mcp`. Two variables (`$NlmCommand`, `$NlmArgs`)
  at the top of `skills/notebooklm-mcp-register/scripts/register-notebooklm-mcp.ps1`.
- **`sf` / `gh` flags** — if the CLIs change, the affected script is the only thing to touch.

### Validate after changes

```text
claude plugin validate ./plugins/mk-boot     # manifest + skill/agent/command frontmatter
claude plugin validate .                      # marketplace.json
```
