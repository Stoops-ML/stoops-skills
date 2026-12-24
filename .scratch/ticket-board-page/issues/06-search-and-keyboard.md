# 06: Full-text search and keyboard control

**What to build:** Search covers the full text of tickets, Specs and maps, not only titles. When closed tickets match but are hidden, the board says how many and offers to show them. The whole page can be used from the keyboard: `/` reaches search, `j` and `k` move between tickets, Enter opens one.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A word found only in a ticket's body finds that ticket, whatever its case, and the other filters still apply (the browser check)
- [ ] A word found in a Spec or a map lists that Feature's document as a link that opens it (same)
- [ ] When hidden closed tickets match, the board gives their number, and its link shows them; with none hidden it says nothing (same)
- [ ] The search is kept in the address and survives a reload and Back; Reset clears it (same)
- [ ] Searching for characters that mean something in HTML or in a pattern (`<b>`, `.*`, `\`, `%`, `&`) finds them literally and breaks nothing, also after a reload (same)
- [ ] The texts aren't parsed until the first search or the first page opened (same)
- [ ] `/` focuses search; `j` and `k` move between visible tickets and stop at the ends; Enter opens the focused one; typing those letters in the search box only types them; shortcuts with Ctrl, Alt or the Windows key are left alone (same)
- [ ] Every control can be reached with Tab and shows its focus (same for reach; how it looks is manual)
- [ ] `bash tests/all.sh --since <base>` passes

## Notes

- This ticket and 07 both change the page. Don't work them at the same time.
- Ticket 05 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 05 is a check of its folder icon by hand.
