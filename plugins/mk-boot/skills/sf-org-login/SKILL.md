---
name: sf-org-login
description: Authenticate the Salesforce sf CLI to a client org via web (browser) login, assign an alias, optionally set it as the default org, and record it in .client-config.json. Use during mk-boot onboarding for the first org, and re-run later to add more orgs (e.g. UAT, prod) to an existing engagement.
---

# sf-org-login

Runs the standard `sf org login web` browser flow, confirms the connection, and records the org.
Re-runnable to add additional orgs mid-engagement.

## Alias convention

- **Client projects** (`projectType: client`): alias = `<clientname>-<environment>`, lowercase/hyphenated — e.g. `acmecorp-dev`, `acmecorp-uat`. Ask for the environment label to build it.
- **Personal projects** (`projectType: personal`): ask the user for the alias directly (no auto-naming).

Read `projectType` and `clientName` from `.client-config.json` when present; otherwise ask.

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/sf-org-login/scripts/login.ps1" -Alias "<alias>" [-SetDefault] [-Environment "<dev|uat|prod>"] [-Force] [-ProjectDir "<path>"]
```

- `-SetDefault` sets this org as the project default (and clears the default flag on other orgs in the config).
- `-Environment` is recorded in the config for client orgs.
- `-Force` re-authenticates even if the alias already exists.

## Behavior

- Requires the `sf` CLI on PATH (never `sfdx`); prints install instructions and exits `3` if missing.
- Idempotent: if the alias is already authenticated, it skips login unless `-Force` is given.
- Confirms via `sf org display` and writes the org (alias, username, environment, isDefault) into `.client-config.json` through the client-config-write script.
- If the browser auth is cancelled/fails, it surfaces the CLI error and does **not** record the org.

The user opens orgs themselves later with `sf org open --target-org <alias>` — this skill stops at authentication.
