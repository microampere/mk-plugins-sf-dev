---
name: client-config-write
description: Create and incrementally update the per-project .client-config.json record for an mk-boot Salesforce client engagement, and keep .gitignore protecting it. Use whenever onboarding state must be saved — client name/type, an authenticated SF org, GitHub repo info, Jira credentials, or NotebookLM/MCP status. Every other mk-boot skill calls this after its step.
---

# client-config-write

Maintains `.client-config.json` — the running record of what onboarding has set up so far — and
ensures it is gitignored. The file is plaintext, local-only, and **never committed**.

All logic lives in `scripts/write-config.ps1`. This SKILL.md is just the trigger: run the script,
passing **only** the fields you want to set. Omitted fields are preserved.

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/client-config-write/scripts/write-config.ps1" [parameters]
```

`-ProjectDir` defaults to the current folder. Useful parameter sets:

| Goal | Parameters |
|---|---|
| Initialize | `-Init -ClientName "AcmeCorp" -ProjectType client` (or `personal`) |
| Record an SF org | `-OrgAlias acmecorp-dev -OrgUsername dev@acme.com -OrgEnvironment dev -OrgIsDefault true` |
| Record GitHub | `-GithubRepoUrl https://github.com/acme/sf -GithubVisibility private -GithubCreatedNew true` |
| Record Jira creds | `-JiraSite https://acme.atlassian.net -JiraEmail you@co.com -JiraApiToken <token> -JiraProjectKey ACME` |
| Mark MCP registered | `-JiraMcpRegistered true` / `-NotebookEnabled true -NotebookMcpRegistered true` |

The full parameter list is the `param(...)` block at the top of the script.

## Guarantees (handled by the script, not by you)

- Creates the schema skeleton if the file is missing; adds `.client-config.json` to `.gitignore` (creating it if needed).
- SF org entries dedupe by alias; `-OrgIsDefault true` clears the default flag on every other org.
- Booleans accept `true`/`false`.
- Malformed existing JSON is backed up to `.client-config.json.bak` and the run aborts — it never silently overwrites.
- Idempotent and safe to re-run.

After running, report the file path and which fields were set. Exit code `0` = success, `2` = error (surface the script's message).
