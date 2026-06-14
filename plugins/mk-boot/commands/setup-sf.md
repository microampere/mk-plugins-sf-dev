---
description: (Re-)run Salesforce setup — scaffold a new SFDX project and/or authenticate an org (add dev/uat/prod orgs anytime).
argument-hint: "[environment or alias]"
---

Run Salesforce setup for the current folder using mk-boot skills. Read `.client-config.json` first to see
what already exists, and only do what's needed (the skills are idempotent).

- **Scaffold (from scratch):** if there is no `sfdx-project.json` and the project should be built from
  scratch, use the **sf-project-scaffold** skill.
- **Authenticate an org (common case):** use the **sf-org-login** skill — including adding a UAT/prod org
  later in an engagement. For client projects build the alias as `<client>-<environment>`; for personal
  projects ask for the alias. Ask whether it should be the default org.

Optional argument — may name an environment (dev/uat/prod) or an alias to use: $ARGUMENTS
