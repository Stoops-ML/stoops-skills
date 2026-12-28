# 07: The watcher follows the board

**What to build:** `/ticket-board --html` starts the watcher, the page says whether it is watching, and the watcher ends once the board is closed. Only the developer's own page can reach it. See stories 3, 5 to 8, 12, 13 and 18 to 20 of the Spec.

**Blocked by:** 06

**Status:** resolved

Watcher criteria are checked by `tests/board-watch.test.sh`, page criteria by the browser check.

- [ ] An open page checks in every 2 seconds. The watcher ends about 150 seconds after the last check-in, also counted from its start, and stays while any tab checks in. A test can shorten the time.
- [ ] It listens on the loopback address only, and refuses a request without the token written beside the page.
- [ ] The page shows "Watching" while a watcher answers and "Not watching for changes", naming `/ticket-board --html`, when none does, and moves between them without a reload.
- [ ] A page written before the watcher started finds it.
- [ ] The browser check's network check allows the page's own files on disk and its watcher, and nothing else.
- [ ] With no watcher, the page shows no script errors and otherwise behaves as before.
- [ ] The `ticket-board` skill starts the watcher as a background command after writing the page for `--html`, and its description mentions `--watch`. Manual: checked in ticket 09.
- [ ] `bash tests/page-check.sh` passes, with the result recorded on this ticket.

## Comments

Resolved at the developer's request on 2026-12-28. **Not built:** nothing in this ticket is implemented.
