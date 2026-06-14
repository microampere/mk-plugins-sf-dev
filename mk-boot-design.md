# mk-boot — Salesforce Client Onboarding Toolkit (Claude Code Plugin)

**Status:** Design spec, ready for implementation
**Owner:** [your name] — Salesforce developer/consultant
**Target build environment:** Windows, PowerShell-primary, Claude Code
**Distribution:** Internal team plugin marketplace (shared GitHub repo)

---

## 1. Problem Statement & Goals

### 1.1 Problem
Every time a new client engagement starts, a significant chunk of setup time goes into repetitive local-machine configuration:

- Setting up the Salesforce codebase (either cloning an existing repo, or building the project structure from scratch when none exists)
- Authenticating the Salesforce CLI to the client's org(s)
- Connecting to GitHub (clone existing repo, or create a new private repo + push initial commit)
- Connecting to Jira (credentials + MCP integration so Claude Code can read/write tickets)
- Connecting to NotebookLM (for client documentation / knowledge base, via MCP)

This is manual, repetitive, error-prone, and not shared across the team — each developer re-does this from scratch for each client.

### 1.2 Goal
Build a **Claude Code plugin** called **`mk-boot`** that:

- Provides modular, reusable, composable **skills** — each handling one piece of the setup (SF project scaffold, SF org login, GitHub clone/create, Jira credentials + MCP, NotebookLM MCP, client config management)
- Provides an **orchestrator agent** that walks through a new-client setup end-to-end, asking only the questions that matter
- Exposes everything via **slash commands** (`/mk-boot:new-client`, `/mk-boot:setup-sf`, etc.) so individual steps can be re-run independently (e.g., if something fails partway, or a new org needs to be added mid-engagement)
- Is **deterministic where possible** — actual work (auth, clone, file writes) happens in PowerShell scripts, not ad-hoc LLM-generated shell commands. SKILL.md files are thin wrappers that tell Claude which script to run with which arguments.
- Is **distributable to the whole team** via a shared GitHub repo configured as a Claude Code plugin marketplace, so every developer can install it with two commands and stay in sync via updates.

### 1.3 Non-goals (v1)
- No VS Code automation (user opens VS Code manually)
- No automated handling of multiple SF orgs beyond the initial default + optionally named additional orgs (no bulk scratch-org provisioning)
- No GUI — everything is CLI/Claude Code driven
- No attempt to build a NotebookLM "create notebook + upload docs" automation beyond registering the MCP server (NotebookLM has no official API; community MCP servers handle the browser-auth bridge)
- Credential storage is **local plaintext, gitignored** — not a secrets vault. Acceptable per explicit user decision (local machine only).

---

## 2. User Context & Constraints

- **OS:** Windows. Scripts should be PowerShell (`.ps1`). Node.js is acceptable where it's clearly the better tool (e.g., if a script needs cross-platform portability later), but PowerShell is the default/primary choice.
- **Salesforce CLI:** Use the modern **`sf` CLI** exclusively. Do **not** use `sfdx` commands (deprecated/old).
- **SF auth method:** Web login (`sf org login web`) — browser popup flow. This is the standard/most common method for this user; JWT/headless auth is out of scope for v1.
- **Workflow shape:** User creates an empty project folder (e.g., `c:\workspace\casemanagementproject`), `cd`s into it, runs `claude`, then invokes `/mk-boot:new-client` (or individual setup commands). Therefore the plugin must be installed at the **user/global** level so it's available in any new folder with zero per-project setup.
- **Team distribution:** Multiple developers, all with access to a shared internal GitHub repo. They should be able to add it as a Claude Code plugin marketplace and install plugins individually (`/plugin install mk-boot@<repo>`), without pulling in unrelated plugins that may live in the same repo in future (e.g., a hypothetical `fsd` plugin).
- **Salesforce Revenue Cloud Advanced (RCA) note:** Not directly relevant to this tool's design, but flagged for context — when this user refers to "Revenue Cloud" or "RCA" in future conversations, it means Revenue Cloud Advanced, not CPQ. No impact on mk-boot itself unless a future skill deals with RCA-specific metadata.

---

## 3. High-Level Architecture

```
mk-boot (Claude Code plugin)
├── skills/        -> 8 modular skills, each: thin SKILL.md + deterministic .ps1 script
├── agents/        -> 1 orchestrator agent (client-onboarding)
└── commands/      -> 5 slash commands (entry points to agent / individual skills)
```

**Design principle:** Skills are the unit of reuse and composability. The agent is the unit of orchestration (sequencing, question-asking, conditional branching). Slash commands are the unit of user-facing invocation.

**Determinism principle:** Every skill's SKILL.md should be reducible to roughly:
> "When [trigger condition], run `scripts/<name>.ps1` with parameters [X, Y, Z], and report the result back to the user."

All actual logic — CLI invocations, file I/O, JSON manipulation, error handling — lives in the PowerShell script, not in prose the model has to interpret and re-derive each time. This makes runs reproducible and reduces token usage / hallucination risk for the "boring" mechanical parts. The model's value-add is in the **agent layer**: deciding what to ask, what order to run things in, and how to handle/explain errors.

---

## 4. Repository & Distribution Model

### 4.1 Repo structure
A single internal GitHub repo (name TBD, e.g. `claude-plugins` or similar) acts as a **plugin marketplace**. It can host multiple plugins over time (e.g., `mk-boot` now, potentially others like `fsd` later), each isolated in its own folder:

```
<team-repo>/
├── .claude-plugin/
│   └── marketplace.json          <- catalog of all plugins in this repo
├── plugins/
│   └── mk-boot/
│       ├── .claude-plugin/
│       │   └── plugin.json       <- plugin metadata
│       ├── skills/
│       │   ├── sf-project-scaffold/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/scaffold.ps1
│       │   ├── sf-org-login/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/login.ps1
│       │   ├── github-clone/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/clone.ps1
│       │   ├── github-create-push/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/create-push.ps1
│       │   ├── client-config-write/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/write-config.ps1
│       │   ├── jira-credentials/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/capture-jira.ps1
│       │   ├── jira-mcp-register/
│       │   │   ├── SKILL.md
│       │   │   └── scripts/register-jira-mcp.ps1
│       │   └── notebooklm-mcp-register/
│       │       ├── SKILL.md
│       │       └── scripts/register-notebooklm-mcp.ps1
│       ├── agents/
│       │   └── client-onboarding.md
│       └── commands/
│           ├── new-client.md
│           ├── setup-sf.md
│           ├── setup-github.md
│           ├── setup-jira.md
│           └── setup-notebooklm.md
└── README.md
```

### 4.2 Team install flow
Each developer runs (once):
```
/plugin marketplace add <org>/<team-repo>
/plugin install mk-boot@<team-repo>
```
Updates: `/plugin marketplace update` pulls the latest version of installed plugins. Installing additional plugins from the same repo later (e.g., `fsd`) is a separate `/plugin install` and doesn't affect `mk-boot`.

### 4.3 Naming / namespacing
Because `mk-boot` is a plugin, Claude Code automatically namespaces its commands as `/mk-boot:<command>`. Typing `/mk-boot` should auto-suggest all five commands:
- `/mk-boot:new-client`
- `/mk-boot:setup-sf`
- `/mk-boot:setup-github`
- `/mk-boot:setup-jira`
- `/mk-boot:setup-notebooklm`

The agent (`client-onboarding`) is similarly namespaced.

---

## 5. Configuration File Spec — `.client-config.json`

Created in the root of each client project folder by `client-config-write`. Added to `.gitignore` immediately on creation (never committed — contains credentials).

### 5.1 Proposed schema
```json
{
  "clientName": "AcmeCorp",
  "projectType": "client",            // "client" | "personal"
  "createdAt": "2026-06-13T12:00:00Z",
  "salesforce": {
    "orgs": [
      {
        "alias": "acmecorp-dev",
        "username": "dev@acmecorp.example",
        "isDefault": true,
        "environment": "dev"
      }
    ]
  },
  "github": {
    "repoUrl": "https://github.com/<org>/acmecorp-sf",
    "visibility": "private",
    "createdNew": true
  },
  "jira": {
    "site": "https://acmecorp.atlassian.net",
    "email": "you@yourcompany.example",
    "apiToken": "<plaintext, gitignored>",
    "projectKey": "ACME",
    "mcpRegistered": true
  },
  "notebookLM": {
    "enabled": true,
    "notebookId": "optional, if known",
    "mcpRegistered": true
  }
}
```

### 5.2 Behavior
- `client-config-write` is called incrementally by other skills (each skill updates its relevant section after completing its work) — not just once at the start. This keeps the config file as a running record of "what's been set up so far" and supports **idempotency**: re-running a skill should check the config first and skip/confirm rather than blindly redo.
- On first invocation in a folder, the skill checks whether `.client-config.json` exists; if not, creates it and ensures `.gitignore` contains the filename (creating `.gitignore` if needed).

---

## 6. Skills — Detailed Specs

Each skill below follows the pattern: **Purpose / Trigger / Inputs / Script responsibilities / Side effects / Idempotency / Error handling**.

### 6.1 `sf-project-scaffold`
- **Purpose:** Create a new SF project structure from scratch when no existing repo/codebase is provided.
- **Trigger:** Agent determines "no existing repo" during `/mk-boot:new-client`, or user runs `/mk-boot:setup-sf` in an empty folder.
- **Inputs:** Project name (defaults to current folder name).
- **Script (`scaffold.ps1`) responsibilities:**
  - Run `sf project generate --name <projectName>` (or appropriate flags to generate in current directory — confirm exact flag, e.g. `--name` vs generating into `.` directly) using **defaults only** — no custom template (explicit decision: "none" for custom scaffold structure).
  - Verify `sf` CLI is installed and at a reasonable version; if missing, surface a clear error with install instructions (do not attempt to install it).
- **Side effects:** Creates `force-app/`, `sfdx-project.json` (note: file name is legacy but still used by `sf` CLI), `.forceignore`, etc. per `sf project generate` defaults.
- **Idempotency:** If `sfdx-project.json` already exists in the folder, skip scaffold and report "project already initialized."
- **Error handling:** Non-zero exit from `sf` → surface raw CLI output to the user; do not attempt automatic fixes.

### 6.2 `sf-org-login`
- **Purpose:** Authenticate the `sf` CLI to a client org via web login and assign an alias.
- **Trigger:** Part of `/mk-boot:new-client`, or standalone via `/mk-boot:setup-sf` (re-runnable to add additional orgs, e.g. UAT, mid-engagement).
- **Inputs:**
  - `projectType` (from `.client-config.json` or asked if missing): `client` or `personal`.
  - If `client`: `clientName` + `environment` (e.g. `dev`, `uat`, `prod`) → alias = `<clientName>-<environment>` (lowercase, hyphenated).
  - If `personal`: alias is asked directly from the user (no auto-naming).
  - Whether this org should be set as default (`--set-default` flag).
- **Script (`login.ps1`) responsibilities:**
  - Run `sf org login web --alias <alias>` (+ `--set-default` if applicable).
  - Confirm the org connected successfully via `sf org display --target-org <alias>`.
- **Side effects:** Updates `.client-config.json` → `salesforce.orgs[]` array (append new org entry; mark `isDefault` accordingly, ensuring only one org has `isDefault: true`).
- **Idempotency:** If alias already exists in `sf org list`, ask whether to re-auth or skip.
- **Error handling:** Browser auth cancelled/failed → surface CLI error, do not write to config.
- **Usage note for the agent:** Once authenticated, the user will commonly use `sf org open` (default org) or `sf org open --target-org <alias>` (named org) directly in their terminal — this skill's job ends at successful authentication + alias assignment, not at "opening" anything.

### 6.3 `github-clone`
- **Purpose:** Clone an existing client repo into the current (empty) project folder.
- **Trigger:** Agent determines "repo exists" during `/mk-boot:new-client`, or standalone via `/mk-boot:setup-github`.
- **Inputs:** Repo URL (or `owner/repo` shorthand for `gh repo clone`).
- **Script (`clone.ps1`) responsibilities:**
  - Verify current folder is empty (or only contains `.client-config.json`/`.gitignore` from a prior step) before cloning, to avoid clobbering.
  - Run `gh repo clone <owner/repo> .` (clone into current directory) — requires `gh auth status` to be authenticated; if not, surface instructions to run `gh auth login` (do not attempt to automate GitHub auth itself in v1).
- **Side effects:** Updates `.client-config.json` → `github.repoUrl`, `github.createdNew: false`.
- **Idempotency:** If `.git` directory already exists, skip and report.
- **Error handling:** Clone failure (auth, 404, non-empty dir) → surface raw error.

### 6.4 `github-create-push`
- **Purpose:** Create a new **private** GitHub repo for a from-scratch project and push the initial commit.
- **Trigger:** Agent determines "no existing repo" path during `/mk-boot:new-client`, after `sf-project-scaffold` has run.
- **Inputs:** Repo name (defaults to project/folder name), owner/org (defaults to user's personal GitHub account unless told otherwise — explicit decision: private by default, personal account by default).
- **Script (`create-push.ps1`) responsibilities:**
  - `git init` (if not already a repo).
  - Create a sensible default `.gitignore` (Salesforce/SF CLI specific: `.sf/`, `.sfdx/`, node_modules, etc.) — merge with the `.client-config.json` gitignore entry from skill 6.5 if both run.
  - `git add . && git commit -m "Initial commit"`.
  - `gh repo create <name> --private --source=. --remote=origin --push`.
- **Side effects:** Updates `.client-config.json` → `github.repoUrl`, `github.visibility: "private"`, `github.createdNew: true`.
- **Idempotency:** If `origin` remote already exists, skip repo creation and report current remote.
- **Error handling:** `gh` not authenticated → surface `gh auth login` instructions, abort before any destructive git operations.

### 6.5 `client-config-write`
- **Purpose:** Initialize and incrementally update `.client-config.json`; manage `.gitignore` entries.
- **Trigger:** Called by the agent at the start of `/mk-boot:new-client` (initialize), and by every other skill (incremental updates). Not typically invoked standalone, but should be directly callable for manual fixes (e.g. `/mk-boot:setup-sf` with a config-repair option).
- **Inputs:** Key path + value to set/merge (e.g., `salesforce.orgs[]` append, `jira.site` set).
- **Script (`write-config.ps1`) responsibilities:**
  - Create `.client-config.json` with skeleton schema (Section 5.1) if it doesn't exist.
  - Perform a deep-merge update of the given key path with the given value (append vs. overwrite depending on path — arrays append, scalars overwrite).
  - Ensure `.client-config.json` is listed in `.gitignore` (create `.gitignore` if missing, append the line if not already present).
- **Side effects:** Writes/updates two files: `.client-config.json`, `.gitignore`.
- **Idempotency:** Safe to call repeatedly; merge logic must not duplicate array entries (e.g., dedupe org aliases).
- **Error handling:** Malformed existing JSON → back up to `.client-config.json.bak` and report to user rather than overwriting silently.

### 6.6 `jira-credentials`
- **Purpose:** Capture Jira site URL, email, and API token from the user, store in `.client-config.json`.
- **Trigger:** Part of `/mk-boot:new-client` (if Jira setup requested), or standalone via `/mk-boot:setup-jira`.
- **Inputs:** Jira site URL (e.g. `https://acmecorp.atlassian.net`), Atlassian account email, Jira API token, project key (optional).
- **Script (`capture-jira.ps1`) responsibilities:**
  - Validate site URL format (basic sanity check, e.g. must be `https://*.atlassian.net` or custom domain — don't over-validate).
  - Write values into `.client-config.json` → `jira.site`, `jira.email`, `jira.apiToken`, `jira.projectKey` via `client-config-write`.
- **Side effects:** Updates config only — does not register the MCP server (that's 6.7).
- **Idempotency:** If `jira.apiToken` already present, ask before overwriting.
- **Error handling:** N/A beyond basic input validation — this skill doesn't call external services.
- **Note:** Where the user gets a Jira API token (Atlassian account settings → Security → API tokens) should be documented in the SKILL.md so Claude can point the user there if asked, but the skill does not automate token creation.

### 6.7 `jira-mcp-register`
- **Purpose:** Register the **official Atlassian Remote MCP Server** with Claude Code for this project, using the credentials captured in 6.6.
- **Trigger:** Runs immediately after `jira-credentials` completes (within `/mk-boot:new-client`), or standalone via `/mk-boot:setup-jira` if credentials already exist in config.
- **Inputs:** Reads `jira.site`, `jira.email`, `jira.apiToken` from `.client-config.json`.
- **Script (`register-jira-mcp.ps1`) responsibilities:**
  - Run `claude mcp add` with the Atlassian Remote MCP Server configuration, using **API token authentication** (stable for CLI use, doesn't require interactive re-auth mid-session — explicit decision based on research).
  - **Important — verify at build time:** Atlassian's MCP endpoints have changed over time (the `/sse` endpoint is being deprecated; `/mcp` + `mcp-remote` proxy is the current recommended approach per Atlassian's docs as of mid-2026). The implementer should check `https://github.com/atlassian/atlassian-mcp-server` for the current recommended invocation at build time rather than hardcoding a possibly-stale endpoint.
  - Scope: register at **project level** (`--scope local` or equivalent, i.e., written to a project-local `.mcp.json`) so each client's Jira connection is isolated to that project folder — not global.
- **Side effects:** Creates/updates a project-local MCP config file (e.g. `.mcp.json`) referencing Atlassian's MCP server with the stored API token. Updates `.client-config.json` → `jira.mcpRegistered: true`.
- **Idempotency:** If already registered for this project, skip and report.
- **Error handling:** `claude` CLI not found / `claude mcp add` failure → surface raw error.

### 6.8 `notebooklm-mcp-register`
- **Purpose:** Register a community NotebookLM MCP server for this project (optional step).
- **Trigger:** Part of `/mk-boot:new-client` only if the user opts in, or standalone via `/mk-boot:setup-notebooklm`.
- **Inputs:** None required beyond confirmation; optionally a notebook ID/link if the user already has one.
- **Script (`register-notebooklm-mcp.ps1`) responsibilities:**
  - Register **`roomi-fields/notebooklm-mcp`** (chosen as the most actively maintained fork as of this design's writing — it patches NotebookLM UI changes within days) via `claude mcp add`, scoped to the project.
  - Surface to the user that first use requires a one-time interactive Google login (browser window opens via the MCP server's auth flow) — the script registers the server but cannot perform this login itself.
  - **Important — verify at build time:** This space (community NotebookLM MCP servers) moves fast; multiple forks exist (PleasePrompto, jacob-bd, alfredang, roomi-fields, others). The implementer should re-check which fork is most actively maintained at build time and keep the server choice **centralized in one place** (e.g., a variable at the top of the script, or a value in `plugin.json`) so swapping forks later is a one-line change, not a multi-file edit.
- **Side effects:** Updates project-local `.mcp.json`. Updates `.client-config.json` → `notebookLM.enabled: true`, `notebookLM.mcpRegistered: true`.
- **Idempotency:** If already registered, skip and report.
- **Error handling:** `claude mcp add` failure → surface raw error.

---

## 7. Agent — `client-onboarding`

### 7.1 Role
Orchestrates the full new-client setup. Asks the user a small set of sequential questions, then calls skills in order, handling branching and reporting progress/errors clearly. This is the **only** component that should contain "judgment" — skills themselves are mechanical.

### 7.2 Question flow (for `/mk-boot:new-client`)
1. **Client name** (free text) → also used to infer `projectType: "client"`. If the user indicates this is a personal/non-client project, set `projectType: "personal"` and skip client-name-based naming downstream.
2. **Does a GitHub repo already exist for this project?** (Y/N)
   - If **Y** → ask for repo URL/owner-repo → `github-clone`
   - If **N** → `sf-project-scaffold` → `github-create-push`
3. **Salesforce org login** — `sf-org-login` for the default org. Ask for environment label (`dev`/`uat`/`prod`/etc.) if `projectType: "client"` to build the alias; ask for alias directly if `personal`. Ask if additional orgs should be authenticated now (loop `sf-org-login` if yes) or deferred.
4. **Jira setup?** (Y/N)
   - If **Y** → `jira-credentials` → `jira-mcp-register`
5. **NotebookLM setup?** (Y/N)
   - If **Y** → `notebooklm-mcp-register`
6. **Summary** — print a final summary of what was set up, what was skipped, and what remains manual (e.g., GitHub auth if `gh` wasn't logged in, NotebookLM browser login).

### 7.3 Error/recovery behavior
- If any skill fails, the agent should **not** continue blindly to the next step — it should report the failure clearly, note what's already been done (via `.client-config.json` state), and tell the user which `/mk-boot:setup-*` command to re-run once the issue is fixed.
- The agent should always check `.client-config.json` at the start of a run to avoid redoing completed steps (idempotent re-entry — e.g., if `/mk-boot:new-client` is run a second time in a partially-set-up folder).

---

## 8. Slash Commands

| Command | Purpose | Calls |
|---|---|---|
| `/mk-boot:new-client` | Full onboarding flow | `client-onboarding` agent (all skills as needed) |
| `/mk-boot:setup-sf` | (Re-)run SF scaffold and/or org login | `sf-project-scaffold`, `sf-org-login` |
| `/mk-boot:setup-github` | (Re-)run GitHub clone or create+push | `github-clone` or `github-create-push` |
| `/mk-boot:setup-jira` | (Re-)run Jira credential capture + MCP registration | `jira-credentials`, `jira-mcp-register` |
| `/mk-boot:setup-notebooklm` | (Re-)run NotebookLM MCP registration | `notebooklm-mcp-register` |

Each standalone command should be safe to run in a folder that already has a `.client-config.json` (reads existing state, only fills in what's missing/requested).

---

## 9. End-to-End Workflow Walkthroughs

### 9.1 New client, no existing repo
```
PS> mkdir c:\workspace\acmecorp-sf
PS> cd c:\workspace\acmecorp-sf
PS> claude
> /mk-boot:new-client
  - Client name: AcmeCorp
  - Repo exists? No
    -> sf-project-scaffold (sf project generate, defaults)
    -> github-create-push (gh repo create --private, push initial commit)
  - SF org login: web login, alias "acmecorp-dev", set as default
    -> additional orgs now? No (defer)
  - Jira setup? Yes
    -> capture site/email/API token
    -> register Atlassian Remote MCP (project-scoped)
  - NotebookLM setup? Yes
    -> register roomi-fields/notebooklm-mcp (project-scoped)
    -> reminder: run one-time Google login on first use
  - Summary printed; .client-config.json + .gitignore written
```

### 9.2 New client, existing repo
```
PS> mkdir c:\workspace\globex-sf
PS> cd c:\workspace\globex-sf
PS> claude
> /mk-boot:new-client
  - Client name: Globex
  - Repo exists? Yes -> https://github.com/globex/sf-core
    -> github-clone (gh repo clone globex/sf-core .)
  - SF org login: web login, alias "globex-uat" (environment = uat)
  - Jira setup? Yes -> capture + register
  - NotebookLM setup? No
  - Summary printed
```

### 9.3 Mid-engagement: adding a UAT org later
```
PS> cd c:\workspace\acmecorp-sf
PS> claude
> /mk-boot:setup-sf
  - Detects default org "acmecorp-dev" already configured
  - Asks: add another org? Yes -> environment "uat"
  - sf-org-login -> alias "acmecorp-uat" (not set as default)
  - .client-config.json updated: salesforce.orgs[] now has 2 entries
```

---

## 10. External Tool/Service Decisions & References

| Concern | Decision | Reference |
|---|---|---|
| SF CLI | `sf` (modern), not `sfdx` | — |
| SF auth | `sf org login web` | — |
| SF scaffold | `sf project generate`, no custom template | — |
| GitHub CLI | `gh` (clone, repo create, push) | — |
| GitHub repo visibility | Private by default | — |
| Jira MCP | Official Atlassian Remote MCP Server, API token auth, project-scoped | github.com/atlassian/atlassian-mcp-server |
| NotebookLM MCP | `roomi-fields/notebooklm-mcp` (most actively maintained fork as of writing; centralize choice for easy swap) | github.com/roomi-fields/notebooklm-mcp |
| Credential storage | `.client-config.json`, plaintext, gitignored, local-only | — |
| Org alias convention | `<clientName>-<environment>` for client projects; user-specified for personal projects | — |

**Build-time verification flags:**
- Atlassian MCP endpoint/auth method (`/sse` vs `/mcp` + `mcp-remote`, API token vs OAuth flags) — check current Atlassian docs.
- NotebookLM MCP fork choice — check which fork is currently best-maintained; keep centralized/swappable.
- Exact `sf project generate` flags for generating into the *current* directory vs. a new subdirectory (avoid creating a nested folder when the user is already in their intended project root).

---

## 11. Naming Conventions Summary

- Plugin name / slash command namespace: **`mk-boot`**
- Slash commands: `/mk-boot:new-client`, `/mk-boot:setup-sf`, `/mk-boot:setup-github`, `/mk-boot:setup-jira`, `/mk-boot:setup-notebooklm`
- Org aliases: `<clientName>-<environment>` (lowercase, hyphenated), e.g. `acmecorp-dev`, `acmecorp-uat`, `acmecorp-prod`; free-form for `projectType: "personal"`
- Config file: `.client-config.json` (gitignored)

---

## 12. Open Questions for Implementation

1. Exact `plugin.json` and `marketplace.json` schemas — confirm current Claude Code plugin spec field requirements at build time.
2. Should `jira-mcp-register` and `notebooklm-mcp-register` use project-scoped (`.mcp.json` in project root, not committed) or user-scoped MCP registration? Design assumes **project-scoped** since credentials differ per client — confirm this is supported cleanly via `claude mcp add` scoping flags.
3. Default `.gitignore` content for SF projects — confirm current recommended ignore patterns for `sf` CLI (e.g., `.sf/`, local config dirs).
4. GitHub repo owner default — currently assumed to be the user's personal account; confirm no team/org default is needed.
5. Whether `sf-org-login` should attempt to detect and warn if the browser-based web login isn't feasible in the current shell context (e.g., remote/headless sessions) — out of scope for v1 but worth a guard/error message.

---

## 13. Appendix — Decision Trail (Q&A Summary)

- **OS / tooling:** Windows; PowerShell primary, Node.js acceptable if needed.
- **Form factor:** Originally considered a standalone CLI tool, refined to Claude Code skills/agents/commands packaged as a plugin (`mk-boot`).
- **SF codebase:** Always need to set up locally; sometimes clone existing repo, sometimes build from scratch (sf CLI, not sfdx, no custom template).
- **SF org auth:** Web login, single default org per project typically, additional orgs addable later with aliases.
- **GitHub:** Clone if repo exists; otherwise create new **private** repo + push initial commit via `gh`.
- **Jira:** Always need credential setup (site, email, API token); set up as official Atlassian Remote MCP Server connection (project-scoped).
- **NotebookLM:** Optional; no official API exists, so use a community MCP server (most actively maintained fork — currently `roomi-fields/notebooklm-mcp`), centralized choice for easy swapping as this ecosystem evolves quickly.
- **Credentials:** Local gitignored `.client-config.json`, plaintext acceptable (local machine only).
- **Folder convention:** User creates project folder (e.g. `c:\workspace\<project>`), `cd`s in, runs `claude` — so `mk-boot` must be installed at user/global level.
- **Org alias convention:** `<clientName>-<environment>` for client work; ask directly for personal/non-client projects.
- **VS Code:** Not automated — user opens it manually.
- **Skill granularity:** 8 skills (scaffold, org login, github clone, github create+push, config write, jira credentials, jira MCP register, notebooklm MCP register) — finer-grained for reuse, without over-fragmenting.
- **Determinism:** SKILL.md files are thin triggers; PowerShell scripts do the actual work.
- **Distribution:** Shared internal GitHub repo as a Claude Code plugin marketplace; `mk-boot` is one plugin among potentially several, installed individually per developer.
- **Naming:** Plugin name `mk-boot` doubles as the slash-command namespace (`/mk-boot:*`) — no separate naming convention needed.
