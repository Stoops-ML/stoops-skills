# 01: The sidebar shows the work that's left

**What to build:** On the Ticket board's page, the sidebar lists only Features that have tickets, hides Completed features behind a checkbox that is on by default, and says how many Features the open and closed tickets are spread over. The copy-command button is gone. See stories 31 to 37 and 41 of the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is checked by the browser check (`tests/page-check.sh`) unless it says otherwise.

- [ ] A Feature without tickets (only a Spec or map) is in neither the sidebar nor the Feature filter, and has no tile on the all-closed view. Its page still opens by its address, also when the board script is given its name.
- [ ] "Hide completed features" is on in a browser that has never set it, and hides Completed features from the sidebar only: the board, the Feature filter and search still cover them.
- [ ] Unticking or ticking the checkbox survives a reload and closing the tab.
- [ ] The counts read "X open across A features and Y closed across B features", in the singular where a number is 1. A and B count every Feature with at least one open or closed ticket, and don't change with the checkbox.
- [ ] The button that copies `/ticket-board --html` is gone; the page's age, "Last update failed" and the "Up next" strip stay.
- [ ] The README's section on the page matches.
- [ ] `bash tests/page-check.sh` passes, with the result recorded on this ticket.
