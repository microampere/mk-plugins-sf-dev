---
name: jira-mcp-register
description: Register the official Atlassian (Rovo) Remote MCP Server with Claude Code for this project, using the API token captured by jira-credentials. Use during mk-boot onboarding right after jira-credentials, or standalone to (re)connect Jira/Confluence for an existing client folder.
---

# jira-mcp-register

Registers the Atlassian remote MCP server with `claude mcp add` so Claude Code can read/write Jira
(and Confluence) for this client. Uses **API-token (Basic) auth** for stable, non-interactive CLI use.

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/jira-mcp-register/scripts/register-jira-mcp.ps1" [-ProjectDir "<path>"] [-Force]
```

Reads `jira.email` and `jira.apiToken` from `.client-config.json` (run `jira-credentials` first).

## Scope decision (important)

Registered at **`local`** scope: the server config — including the auth token — is stored in
`~/.claude.json` keyed to this project's path. It is **per-project, private, and never written into
the repo**. (`project` scope would put the token in a committable `.mcp.json`, which we avoid.)

## Behavior

- Requires the `claude` CLI on PATH; exits `3` if missing.
- Builds `Authorization: Basic base64(email:token)` and registers `https://mcp.atlassian.com/v1/mcp` over HTTP transport.
- Idempotent: skips if a server named `atlassian` is already registered (use `-Force` to re-register).
- Sets `jira.mcpRegistered = true`.
- **Build-time note:** Atlassian's endpoint/auth changes over time. The endpoint is a single variable at the top of the script — verify against Atlassian's docs and update there if needed.

After it runs, tell the user to run `/mcp` in Claude Code to confirm the connection.
