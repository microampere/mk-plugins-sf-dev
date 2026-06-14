---
name: github-create-push
description: Create a NEW private GitHub repo for a from-scratch Salesforce project and push the initial commit, using git + the gh CLI, then record it in .client-config.json. Use during mk-boot onboarding on the "no existing repo" path, after sf-project-scaffold has run.
---

# github-create-push

Initializes git, writes a Salesforce-aware `.gitignore`, makes the first commit, and creates + pushes
a **private** repo (personal account by default).

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/github-create-push/scripts/create-push.ps1" [-Name "<repo-name>"] [-Owner "<org>"] [-Visibility private|public|internal] [-ProjectDir "<path>"]
```

- `-Name` defaults to the folder name. `-Owner` defaults to the authenticated personal account. `-Visibility` defaults to `private`.

## Behavior

- Requires `git` and an **authenticated** `gh`. If `gh auth status` fails it exits `4` **before making any git changes**.
- Ensures `.gitignore` covers `.sf/`, `.sfdx/`, `node_modules/`, `*.log`, and `.client-config.json` (merged, never clobbered) so credentials are never committed — done before `git add`.
- Idempotent: if an `origin` remote already exists, it skips creation, records the existing URL, and exits `0`.
- If no commit gets created (usually an unset git identity), it exits `6` with the exact `git config` commands to fix it.
- Records `github.repoUrl`, `github.visibility`, and `github.createdNew = true`.

Run `sf-project-scaffold` first on the from-scratch path so there is real content to commit.
