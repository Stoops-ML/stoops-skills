# 03: Filters on a Feature's page

**What to build:** A Feature's page has the board's search, Status, Type, Blocked, Reset and Sort over its ticket list. The selections are the board's own, so they carry from one to the other, and the Feature page's address keeps them. See stories 21 to 30 of the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is checked by the browser check (`tests/page-check.sh`) unless it says otherwise.

- [x] A Feature's page with tickets has search, Status, Type, Blocked, Reset and Sort, and no Feature filter. A Feature without tickets shows its note and no filter row.
- [x] A selection made on the board applies on a Feature's page, and the reverse. The board's Feature selection doesn't affect a Feature's page.
- [x] Resolved and wontfix tickets are hidden by default. Open tickets stay first.
- [x] A Completed feature's page says everything is closed and offers to show the closed tickets.
- [x] The dropdowns' counts are of this Feature's tickets.
- [x] A search that also matches closed tickets says how many and offers to show them.
- [x] The filters and search narrow the ticket list only: the Spec and map show whole.
- [x] Reload, Back and opening the address afresh keep the filters.
- [x] `/` on a Feature's page reaches its search box and stays on the page; `j` and `k` move between the tickets showing.
- [x] An open tab still waits to reload while a dropdown is open or search is being typed in, on a Feature's page too.
- [x] The README's section on the page matches.
- [ ] `bash tests/page-check.sh` passes, with the result recorded on this ticket, including the `speed` group.

## Comments

Built test-first; the new cases are the browser check's `narrowing` group.

Results, with other agents' tests running on the same machine:

- `bash tests/all.sh --since a2886e4`: the 5 selected suites passed (before the last change to `page.html`, which only the browser check covers).
- `bash tests/page-check.sh`, final code: 361 cases passed; 5 `speed` limits failed.
- `bash tests/page-check.sh speed`, same code, run on its own: all passed (board load 295 ms, filter 37 ms, first search 44 ms). Runs of the base page (`a2886e4`) failed the same limits with much the same medians (load 516 ms, filter 73 ms), so the failures look like load. The last criterion stays open until one full run is clean.

Choices to check:

- Reset on a Feature's page leaves the board's Feature selection as it is.
- Links to a Feature's page carry the selections in their address, so an address without them means the starting ones.
- The search's "Also in:" list of Specs and maps stays on the board only.

Older cases changed to match: a Feature's page hides closed tickets, and links to one carry the selections.
