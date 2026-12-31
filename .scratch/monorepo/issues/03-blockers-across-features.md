# 03: Blockers across Features

**What to build:** A ticket can wait on a ticket in another Feature or Component by naming its path from the repo root on the `Blocked by:` line. The board follows it, and a blocker that points to no ticket is shown as broken and keeps blocking. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A `Blocked by:` entry is a bare number (a ticket in the same Feature) or a ticket file's path from the repo root, with or without backticks, and one line may mix both
- [ ] A ticket blocked by a path stays blocked until that ticket is resolved or wontfix, and is not the frontier meanwhile
- [ ] The board and the page show a cross-Feature blocker as its Component, Feature and number, and the page links to it
- [ ] Digits inside a path are never read as ticket numbers, including digits in a slug
- [ ] An entry that resolves to no ticket, by number or by path (a `../` path included), blocks, is shown as broken, and keeps the ticket off the frontier
- [ ] Text in parentheses on the line is still ignored
- [ ] The rule lives in the shared ticket library only
- [ ] The ticket performance suite passes with its bounds no higher
- [ ] `bash tests/page-check.sh` passes, with a case for a cross-Feature and a broken blocker (run by hand)
- [ ] This repo's own tickets show no broken blocker, or each one that does is fixed
- [ ] `bash tests/all.sh --since <base>` passes
