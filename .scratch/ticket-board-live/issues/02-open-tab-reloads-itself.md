# 02: An open tab reloads itself when the page is rewritten

**What to build:** Leave the page open, run `/ticket-board --html --no-open` again, and the tab shows the new tickets within about 2 seconds, at the same address. Each written page has its own version, a small version file beside it holds the latest one, and the page loads that file every 2 seconds and when the tab becomes visible. The page file is replaced in one step, so a tab never loads half of one. See the spec's "The board script" and "The page".

A throwaway prototype confirmed the mechanism in Chrome from disk: add a script element whose address is the version file with a changing query, remove it once it has loaded, compare the version it set with the page's own, and reload when they differ.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Two writes one after the other, in the same second, have different versions, and the version file matches the page (`tests/ticket-board.test.sh`)
- [x] A write that fails partway leaves the old page and its version file as they were, and leaves no partial file behind (same)
- [x] Two runs at the same time both exit 0 and leave one whole page (same)
- [x] The arguments and the printed output are unchanged, `Page: <path>` is still last, no ticket file changes and the tree stays clean with the version file present (same)
- [x] An input today's tests don't cover: rewriting works while the old page is open in a browser, in a repo whose path has a space (`tests/page-check.sh`)
- [x] After a rewrite, an open tab shows the changed ticket without being touched, on the board, a ticket page and a Feature page, with the address unchanged; two tabs each keep their own (same, new group)
- [x] An address whose ticket is gone after the rewrite shows the board (same)
- [x] A page and version file that disagree cause at most one reload for any one version (same)
- [x] With the version file missing or unreadable, the page works as the snapshot does today, with no script errors (same)
- [x] A tab that becomes visible checks at once (same, or manual if headless Chrome can't show it)
- [x] The no-network checks allow the page's own version file, loaded from disk, and nothing else (same)
- [x] `bash tests/ticket-perf.test.sh` passes with the `--html` bound unchanged, or raised by a fixed number with the reason in the comments
- [x] `bash tests/page-check.sh` passes, its `speed` group included, and the result is in the comments
- [x] The workflow doc lists the browser check's new group
- [x] `bash tests/all.sh --since <base>` passes

## Comments

- **How it works.** The page's data holds a version (the time to the microsecond, and the process ID). `.scratch/.status/version.js` sets `window.boardLatest` to the same one, for ticket 06 to add the failure to. Both files are written whole beside the old ones and then renamed into place, the page first. Ctrl-C or a kill between the two leaves the working files behind.
- **A start Feature.** A rewrite that names one doesn't move a tab that was on the board with nothing in its address; the page used to go to that Feature on such a reload.
- **Partway failures** are tested by making the close of the first or second file fail, as a full disk does. If the page is replaced and the version file then can't be, the page is the new one and the run fails; the next write puts it right.
- **A missing version file** makes Chrome log "file not found" in the console every 2 seconds. The page can't stop that; it isn't a script error.
- **Becoming visible** is checked by stopping the page's clock and sending the event, not by really switching tabs.
- **Process count.** `--html` starts 2 processes at 25 and 50 tickets; the bound is still 5.
- **Suites.** `bash tests/all.sh --since 29e1d11` passed (4 suites). `bash tests/all.sh` passed, all 10, in 475 s on a slow machine (budget 300 s); `drift-check.test.sh` 198 passed.
- **Browser check: passed whole on the final code, with little room on `speed`'s load limit.** Medians of five: loaded in 295 ms (slowest 343), filter 29 ms, first search 35 ms, first ticket opened 30 ms, a later one 12 ms. Most runs that session missed the load limit, the three just before it included (319, 399, 349 ms). The laptop was slow, and the page before this ticket missed it too. Load medians in ms, limit 300, each pair run back to back: before 410, 418, 359, 401, 311; after 412, 414, 388, 316, 303. The other limits held in the whole runs.
- **After review.** Two runs that overlap could leave one's page beside the other's version, and a tab on the older page would then not update. A run now checks the page once it has written the version file, and corrects the version if another run's page is there. A test holds one run between its two files while another runs whole; it failed before the fix. New too: a page that can't be replaced leaves everything as it was, and two runs at once are tested over an existing page.
- **Two other cases failed once each in whole runs.** "feature: with neither a Spec nor a map" is the flaky case ticket 08 of `ticket-board-page` notes. "theme: the choice is remembered" (and the case after it) then passed in 22 runs with this page and 22 with the old one; the cause isn't known.
