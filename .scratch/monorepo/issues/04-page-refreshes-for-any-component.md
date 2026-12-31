# 04: The page refreshes for any Component

**What to build:** An open Ticket board page is rewritten when a ticket, Spec or map changes in any Component, however deep, and also when a new Component gets its first ticket. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] Adding, editing, renaming or deleting a ticket, Spec or map under any Component's `.scratch/` rewrites the page
- [ ] A `.scratch/` created after the page was written is picked up
- [ ] A change in an ignored folder, a nested repo or a worktree rewrites nothing
- [ ] A session whose directory is inside a Component refreshes the root's page
- [ ] With no page the hook still does nothing, and with nothing changed it stays within its current cost in a repo with many Components and many files; the trial notes give the times at two sizes
- [ ] `bash tests/all.sh --since <base>` passes
