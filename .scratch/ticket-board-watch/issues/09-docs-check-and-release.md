# 09: Docs, end-to-end check and release

**What to build:** The finished board is described, tried in a real session and released.

**Blocked by:** 01, 02, 03, 08

**Status:** resolved

- [ ] The README covers the watcher (how it starts, pauses and stops) and the page's new parts, and says the page talks only to the watcher on the reader's own machine. It no longer says the page makes no network request.
- [ ] The workflow doc matches the suites and the browser check's groups.
- [ ] Manual: in a real session, `/ticket-board --html` starts the watcher and a hand edit shows in the tab.
- [ ] Manual: the watcher is gone a few minutes after the tab is closed, and after the session ends.
- [ ] Manual: a tab left in the background for more than five minutes is still watched.
- [ ] `bash tests/all.sh` and `bash tests/page-check.sh` pass, with the results recorded on this ticket.
- [ ] The plugin's minor version is bumped in its own commit.

## Comments

Resolved at the developer's request on 2026-12-28. **Not built:** nothing in this ticket is implemented.
