---
name: sf-project-scaffold
description: Scaffold a brand-new Salesforce DX project (force-app/, sfdx-project.json, .forceignore) into the current folder using the modern sf CLI with default template. Use during mk-boot onboarding when there is NO existing repo/codebase to clone and the project must be built from scratch.
---

# sf-project-scaffold

Creates a standard SFDX project **in the current folder** (not a nested subfolder) via
`sf project generate`. Used on the "from scratch" path, before `github-create-push`.

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/sf-project-scaffold/scripts/scaffold.ps1" [-Name "<project-name>"] [-ProjectDir "<path>"]
```

- `-Name` defaults to the current folder's name; it sets the SFDX project name.
- `-ProjectDir` defaults to the current folder.

## Behavior

- Requires the `sf` CLI on PATH (modern CLI only — never `sfdx`). If missing, it prints install instructions and exits `3` — **do not** try to install it automatically.
- Idempotent: if `sfdx-project.json` already exists, it reports "already initialized" and exits `0`.
- Generates into a temp dir, then moves files in-place; merges any sf-generated `.gitignore` with an existing one and never overwrites `.client-config.json`.
- On `sf` failure, surfaces the raw CLI output and exits with the CLI's code — no automatic fixes.

Report which files were created. Next step on the from-scratch path is usually `github-create-push`.
