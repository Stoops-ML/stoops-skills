# 03: A reload keeps your place

**What to build:** When the tab reloads itself, the reader carries on where they were: same scroll position on every kind of page, same collapsed Features, same focus. It never reloads under someone typing in search or choosing from a dropdown; it waits, then reloads. Today only the address and the board's scroll position survive, and ticket and Feature pages go back to the top. See the spec's "When it waits" and "What a reload keeps".

**Blocked by:** 02 (an open tab reloads itself)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] After a rewrite, the scroll position is the same on the board, a long ticket page and a long Feature page (`tests/page-check.sh`, in the group ticket 02 added)
- [x] Filters, search text and sort are as they were (same)
- [x] Collapsed Features stay collapsed, and a Feature new since the last write shows expanded (same)
- [x] A focused ticket row is still focused, and `j` moves on from it; a focused search box is still focused with the cursor where it was (same)
- [x] When the focused ticket or the collapsed Feature has gone, the page still loads with no script errors (same)
- [x] No reload within 2 seconds of the last key typed in search, and one follows after that without further input; a focused search box with no typing doesn't hold it back (same)
- [x] No reload while a dropdown is open, and one follows once it is closed (same)
- [x] Two tabs on different addresses each keep their own place (same)
- [x] Following a link to a ticket or a Feature still starts at the top, and Back to the board still returns to where it was left (same, with the existing `back` group)
- [x] `bash tests/page-check.sh` passes in full, and the result is in the comments
- [x] `bash tests/all.sh --since <base>` passes

## Comments

- **How it works.** As the page goes away it notes the reader's place for the tab: scroll position, collapsed Features, the focused ticket row or the search box's cursor, and the board's address. A page that was reloaded takes it up again; one opened by a link doesn't. A reload by hand (F5) keeps the place too.
- **Beyond the criteria.** A reload on a ticket or Feature page used to drop the board's filters, search and sort from its "All tickets" link, since that page's address doesn't hold them. They are kept now.
- **Row heights.** The page's estimate for rows not yet drawn was 1 px too tall, and 14 px on a narrow board, so the page shifted as they came into view. Both are corrected. Titles that wrap still make rows of different heights on a narrow board, so a reload draws every row once before it scrolls. A copy without that step fails the narrow case.
- **A collapsed Feature that goes and comes back** shows expanded.
- **Waiting.** A held reload runs when the dropdown closes, or 2 seconds after the last key. A dropdown left open on the board doesn't hold back a ticket page.
- **Not kept,** since the spec doesn't list them: focus on anything else (a button, a sidebar link), and the scroll position of the sidebar and of a Feature's outline.
- **Browser check.** Most of the new cases failed on the old page first; the rest guard what already worked. On the final code `bash tests/page-check.sh` passed whole, in 2 min 58 s. `speed` medians: loaded in 291 ms (slowest 313, limit 300), reloaded halfway down in 189 ms, filter 31 ms, first search 44 ms, first ticket opened 30 ms, a later one 9 ms.
- **Suites.** `bash tests/all.sh --since 771467e` selected every suite because of a stray untracked file, since removed, so it was a full run: all 10 passed, `drift-check.test.sh` 198 passed, in 420 s (budget 300 s). After the review fixes the same command selected 3 suites, and all passed.
- **After review.** A tab whose ticket has gone now shows the board with the filters, search and sort it had, and its address changes to the board's. A filter whose status no ticket has for a while is no longer lost by a reload on a ticket page. The saved place names its address, so it can't be applied to another page. `speed` now times a reload too. The test that a dropdown holds a reload back now proves that closing it brings the reload, not the 2-second look.
