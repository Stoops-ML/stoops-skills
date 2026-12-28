# 03: Filters on a Feature's page

**What to build:** A Feature's page has the board's search, Status, Type, Blocked, Reset and Sort over its ticket list. The selections are the board's own, so they carry from one to the other, and the Feature page's address keeps them. See stories 21 to 30 of the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is checked by the browser check (`tests/page-check.sh`) unless it says otherwise.

- [ ] A Feature's page with tickets has search, Status, Type, Blocked, Reset and Sort, and no Feature filter. A Feature without tickets shows its note and no filter row.
- [ ] A selection made on the board applies on a Feature's page, and the reverse. The board's Feature selection doesn't affect a Feature's page.
- [ ] Resolved and wontfix tickets are hidden by default. Open tickets stay first.
- [ ] A Completed feature's page says everything is closed and offers to show the closed tickets.
- [ ] The dropdowns' counts are of this Feature's tickets.
- [ ] A search that also matches closed tickets says how many and offers to show them.
- [ ] The filters and search narrow the ticket list only: the Spec and map show whole.
- [ ] Reload, Back and opening the address afresh keep the filters.
- [ ] `/` on a Feature's page reaches its search box and stays on the page; `j` and `k` move between the tickets showing.
- [ ] An open tab still waits to reload while a dropdown is open or search is being typed in, on a Feature's page too.
- [ ] The README's section on the page matches.
- [ ] `bash tests/page-check.sh` passes, with the result recorded on this ticket, including the `speed` group.
