---
description: (Re-)run Jira setup — capture Atlassian credentials and register the Atlassian MCP server for this project.
---

Set up Jira for the current project using mk-boot skills. Read `.client-config.json` first.

1. If credentials aren't stored yet (or need updating), use the **jira-credentials** skill — gather the
   site URL, account email, API token, and optional project key. If the user needs a token, point them to
   Atlassian → Security → API tokens.
2. Then use the **jira-mcp-register** skill to register the Atlassian (Rovo) MCP server with API-token
   auth at local scope (the token never lands in the repo).

When done, tell the user to run `/mcp` to verify the Jira/Confluence connection.
