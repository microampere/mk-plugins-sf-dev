---
description: Full new-client Salesforce onboarding — scaffold/clone the project, authenticate orgs, and set up GitHub, Jira, and NotebookLM, end to end.
argument-hint: "[client name]"
---

Launch the **client-onboarding** agent (from the mk-boot plugin) to run the complete new-client setup in
the current folder. Use it as a subagent.

If a client name was supplied as an argument, pass it to the agent as the client name:

$ARGUMENTS

The agent reads any existing `.client-config.json` first (so this is safe to re-run on a partially
set-up folder), asks only the questions it needs, delegates each step to a skill, stops cleanly on any
failure, and prints a final summary of what was set up, skipped, or left as a manual step.
