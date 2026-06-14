---
name: github-clone
description: Clone an EXISTING client GitHub repository into the current project folder using the gh CLI, then record it in .client-config.json. Use during mk-boot onboarding when the client already has a repo (the "repo exists" path).
---

# github-clone

Clones an existing repo into the current folder. Works even if `.client-config.json` / `.gitignore`
were already created (it clones via a temp dir and moves the contents in).

## Run it

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/skills/github-clone/scripts/clone.ps1" -Repo "<owner/repo or URL>" [-ProjectDir "<path>"]
```

## Behavior

- Requires `gh` installed **and authenticated**. If `gh auth status` fails, it prints "run `gh auth login`" and exits `4` (auth is not automated in v1).
- Idempotent: if `.git` already exists, it skips and exits `0`.
- Refuses to run if the folder contains anything other than the onboarding files (`.client-config.json`, `.gitignore`) — exits `5` rather than clobbering.
- Records `github.repoUrl` and `github.createdNew = false` in the config.

This is the alternative to `github-create-push` (used on the from-scratch path). The agent picks one based on whether a repo already exists.
