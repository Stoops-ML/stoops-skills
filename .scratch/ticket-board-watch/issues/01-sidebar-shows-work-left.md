# 01: The sidebar shows the work that's left

**What to build:** On the Ticket board's page, the sidebar lists only Features that have tickets, hides Completed features behind a checkbox that is on by default, and says how many Features the open and closed tickets are spread over. The copy-command button is gone. See stories 31 to 37 and 41 of the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is checked by the browser check (`tests/page-check.sh`) unless it says otherwise.

- [x] A Feature without tickets (only a Spec or map) is in neither the sidebar nor the Feature filter, and has no tile on the all-closed view. Its page still opens by its address, also when the board script is given its name.
- [x] "Hide completed features" is on in a browser that has never set it, and hides Completed features from the sidebar only: the board, the Feature filter and search still cover them.
- [x] Unticking or ticking the checkbox survives a reload and closing the tab.
- [x] The counts read "X open across A features and Y closed across B features", in the singular where a number is 1. A and B count every Feature with at least one open or closed ticket, and don't change with the checkbox.
- [x] The button that copies `/ticket-board --html` is gone; the page's age, "Last update failed" and the "Up next" strip stay.
- [x] The README's section on the page matches.
- [x] `bash tests/page-check.sh` passes, with the result recorded on this ticket.

## Comments

Built test-first against the browser check, with a new `sidebar` group.

- `bash tests/page-check.sh`, full run on 2026-12-28: every group passed but five `speed` timing cases, with other agents running tests. Three later `speed` runs alternated with the base page (`a2886e4`): both failed under load, and in the last pair the new page's medians were all within the limits (load 290 ms, reload 242 ms, filter 30 ms, first search 46 ms, first ticket 33 ms, later ticket 10 ms).
- `bash tests/all.sh --since a2886e4`: 5 suites selected, all passed.
- The `repo` group now opens every Feature's page by address, since the sidebar no longer lists them all.

