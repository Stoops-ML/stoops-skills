# 06: The watcher rebuilds the board on hand edits

**What to build:** `board.sh --watch` writes the page and then keeps it up to date while it runs, whoever changes the files, so that an open tab shows the developer's own edits within a few seconds. See "The watcher" in the Spec, and stories 1, 2, 4, 9, 10 and 11.

**Blocked by:** 04, 05

**Status:** resolved

Each criterion is checked by a new suite, `tests/board-watch.test.sh`, unless it says otherwise.

- [ ] With `--watch`, a ticket added, changed, renamed or deleted, a changed Spec and a new Feature reach the page's data. With nothing changed, the page isn't rewritten.
- [ ] `--watch` alone opens no browser; with `--html` it opens the page unless `--no-open` is given.
- [ ] A second start in the same repo says a watcher is already running and ends. Another repo or worktree gets its own. A claim left by a dead watcher doesn't stop the next.
- [ ] The watcher ends when the page is deleted, and when what started it ends.
- [ ] It never rewrites while the hook is rewriting, and a failed or hung rewrite is recorded as the hook's is and cleared by the next good one.
- [ ] No ticket file changes and the git tree stays clean.
- [ ] `tests/ticket-perf.test.sh` bounds what a look that finds nothing changed starts, at 25 and 50 tickets.
- [ ] The new suite has its `# Covers:` header, and the workflow doc describes it.

## Comments

Resolved at the developer's request on 2026-12-28. **Not built:** nothing in this ticket is implemented.
