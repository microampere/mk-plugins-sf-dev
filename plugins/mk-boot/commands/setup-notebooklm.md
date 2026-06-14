---
description: (Re-)run NotebookLM setup — register a community NotebookLM MCP server for this project.
---

Set up NotebookLM for the current project using the **notebooklm-mcp-register** skill. Read
`.client-config.json` first; if a NotebookLM server is already registered, skip unless the user wants to
re-register.

Optionally pass a notebook ID/link if the user already has one.

After registering, remind the user about the **one-time Google login** on first use (in Claude Code, say
"Log me in to NotebookLM"), and to run `/mcp` to verify the connection.
