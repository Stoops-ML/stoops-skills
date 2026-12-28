# 02: "Specs and maps" page

**What to build:** A "Specs and maps" link under "All tickets" opens a page listing every Feature that has a Spec or a map, so that each document can be reached from one place, including those of Completed features and of Features without tickets. See stories 38 to 40 of the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is checked by the browser check (`tests/page-check.sh`) unless it says otherwise.

- [ ] The link is under "All tickets", is marked as current while its page shows, and the page has its own address.
- [ ] The page lists, in name order, every Feature with a Spec or map, and no other. Each entry shows the Feature's ticket counts or its note, and a link to each of its documents that opens that document.
- [ ] Completed features and Features without tickets are listed.
- [ ] A reload stays on the page and keeps the scroll position, and Back from a document returns to it.
- [ ] A repo with no Spec or map says so on the page.
- [ ] The page doesn't scroll sideways at 400 px.
- [ ] The README's section on the page matches.
- [ ] `bash tests/page-check.sh` passes, with the result recorded on this ticket.
