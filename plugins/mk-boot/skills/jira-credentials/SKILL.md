---
name: jira-credentials
description: Capture a client's Jira/Atlassian credentials (site URL, account email, API token, optional project key) and store them in .client-config.json. Use during mk-boot onboarding before registering the Jira MCP server. Does not contact Atlassian or register any MCP.
---

# jira-credentials

Stores Jira connection details in the gitignored `.client-config.json`. Pair it with
`jira-mcp-register`, which consumes these values.

## Getting an API token

If the user doesn't have one: Atlassian account → **Security → API tokens** →
<https://id.atlassian.com/manage-profile/security/api-tokens> → "Create API token". This skill does
**not** create tokens for them.

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/jira-credentials/scripts/capture-jira.ps1" -Site "https://acme.atlassian.net" -Email "you@company.com" -ApiToken "<token>" [-ProjectKey "ACME"] [-Force] [-ProjectDir "<path>"]
```

Gather the four values from the user first (the token will appear in the command/transcript — acceptable per the local-plaintext design, but don't echo it back unnecessarily).

## Behavior

- Light validation only: the site must look like `https://...`.
- Idempotent: if a token is already stored, it leaves it unchanged unless `-Force` is given.
- Writes `jira.site`, `jira.email`, `jira.apiToken`, `jira.projectKey` via client-config-write.

Next: `jira-mcp-register`.
