---
description: (Re-)run GitHub setup — clone an existing client repo, or create a new private repo and push the initial commit.
argument-hint: "[owner/repo or URL]"
---

Set up GitHub for the current project using mk-boot skills. Read `.client-config.json` first.

Pick the path:
- **Repo exists** → if the user provides `owner/repo` or a URL (possibly in the argument below) and the
  folder isn't a git repo yet, use the **github-clone** skill.
- **From scratch** → make sure the SFDX project exists first (use sf-project-scaffold if needed), then use
  the **github-create-push** skill to create a private repo and push the initial commit.

If `gh` is not authenticated, relay the skill's instruction to run `gh auth login`, then stop.

Optional argument: $ARGUMENTS
