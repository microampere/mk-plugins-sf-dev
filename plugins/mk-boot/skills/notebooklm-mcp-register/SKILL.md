---
name: notebooklm-mcp-register
description: Register a community NotebookLM MCP server with Claude Code for this project (optional onboarding step), so Claude can query the client's NotebookLM knowledge base. Use during mk-boot onboarding only if the user opts in, or standalone via /mk-boot:setup-notebooklm.
---

# notebooklm-mcp-register

Registers a stdio NotebookLM MCP server (run via `npx`). Optional — only when the user wants it.
NotebookLM has no official API, so this uses a community server.

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/notebooklm-mcp-register/scripts/register-notebooklm-mcp.ps1" [-NotebookId "<id>"] [-ProjectDir "<path>"] [-Force]
```

## Behavior

- Requires the `claude` CLI; warns if `npx` (Node.js ≥ 18) is missing (the server registers but won't start until Node is installed).
- Registers at **`local`** scope (per-project, in `~/.claude.json`, not committed) — consistent with the Jira MCP.
- Idempotent: skips if a `notebooklm` server already exists (use `-Force`).
- Sets `notebookLM.enabled = true` and `notebookLM.mcpRegistered = true` (and `notebookId` if provided).

## Tell the user (important)

First use needs a **one-time Google login**: in Claude Code, say *"Log me in to NotebookLM"* and complete
the browser sign-in. The script registers the server but cannot perform that login.

## Build-time note

The fork choice is centralized in two variables (`$NlmCommand`, `$NlmArgs`) at the top of the script.
This space moves fast (roomi-fields, PleasePrompto, Pantheon-Security, …) — verify the best-maintained
fork at build time and change it there only.
