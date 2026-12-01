# Has Matt's setup run?

The one definition of "Matt's setup has run", shared by `/conform` and `/whats-next`. Matt's setup is `/setup-matt-pocock-skills` from mattpocock-skills. Never write or repair its files: if a signal is missing, the answer is to tell the user to run it.

Setup has run when **both** signals hold:

1. **Instructions section.** `CLAUDE.md` or, if there is no `CLAUDE.md`, `AGENTS.md`, at the repo root has a line that is exactly `## Agent skills`, ignoring trailing whitespace and a trailing carriage return (CRLF files). Call that file the **instructions file**: it's where the stoops-skills section goes.
2. **Issue tracker doc.** `docs/agents/issue-tracker.md` exists.

If either signal is missing, setup hasn't run. Say so in these words, name which signal was missing, and stop. Write nothing:

> Matt's setup hasn't been run here. Run `/setup-matt-pocock-skills`, then run `/conform` again.

(`/whats-next` swaps the last words for its own recommendation.)
