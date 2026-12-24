# 06: Full-text search and keyboard control

**What to build:** Search covers the full text of tickets, Specs and maps, not only titles. When closed tickets match but are hidden, the board says how many and offers to show them. The whole page can be used from the keyboard: `/` reaches search, `j` and `k` move between tickets, Enter opens one.

**Blocked by:** none

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A word found only in a ticket's body finds that ticket, whatever its case, and the other filters still apply (the browser check)
- [x] A word found in a Spec or a map lists that Feature's document as a link that opens it (same)
- [x] When hidden closed tickets match, the board gives their number, and its link shows them; with none hidden it says nothing (same)
- [x] The search is kept in the address and survives a reload and Back; Reset clears it (same)
- [x] Searching for characters that mean something in HTML or in a pattern (`<b>`, `.*`, `\`, `%`, `&`) finds them literally and breaks nothing, also after a reload (same)
- [x] The texts aren't parsed until the first search or the first page opened (same)
- [x] `/` focuses search; `j` and `k` move between visible tickets and stop at the ends; Enter opens the focused one; typing those letters in the search box only types them; shortcuts with Ctrl, Alt or the Windows key are left alone (same)
- [x] Every control can be reached with Tab and shows its focus (same for reach; how it looks is manual)
- [x] `bash tests/all.sh --since <base>` passes

## Notes

- This ticket and 07 both change the page. Don't work them at the same time.
- Ticket 05 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 05 is a check of its folder icon by hand.
- **Results (2026-12-24).** `bash tests/page-check.sh`: all passed. At 500 tickets, after the last change to the check: loaded in 294 ms (slowest 302 ms); filter applied in 34 ms; first search, which parses the texts and matches every ticket, in 41 ms (slowest 49 ms); ticket opened in 39 ms. `bash tests/all.sh`, the full run, which includes everything `--since a3ad72a` would select: all passed in 589 s, over the 300 s budget; `drift-check.test.sh` 198 passed.
- **How focus looks** was checked from headless Chrome screenshots, not by hand: the ring shows unclipped, light and dark, on a row, a sidebar link, a dropdown's checkbox, a link in the search's note and a group's header.
- **Choices the criteria left open.** The hidden count leaves out closed matches that ticking their status would not show (the Blocked filter narrowed). Specs and maps follow only the Feature filter. `/` on a ticket's or Feature's page goes to the board first.
- **After review.** In a repo with Specs or maps and no tickets, a search now lists the ones that match. After the fixes, `bash tests/page-check.sh` and `bash tests/all.sh --since a3ad72a` passed.
- **Left to check by hand** (the open box; Tab's reach is checked by the browser check): run `/ticket-board --html`, then press Tab through the board, an open dropdown, a ticket's page and a Feature's page, in light and in dark, and see that each focused control shows a ring. Then tick the box and set `Status: resolved`.
- Ticket 06 was taken off 08's `Blocked by:`: 08 needs only this ticket's code, which has landed.

**Checked by hand (2026-12-24).** The user reported that every control shows its focus ring under Tab, light and dark.
