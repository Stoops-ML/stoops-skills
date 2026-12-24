# 02: README shows both build routes

**What to build:** The README presents `/implement-spec` in the main flow as the alternative to `/implement`. The diagram matters most, since readers are more likely to look at it than read the text.

**Blocked by:** 01 (the trial). If the trial finds a broken Requirements rule, this also waits for its fix.

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The flow diagram branches after `/to-tickets`: "one ticket at a time" to `/implement`, then `/code-review`; "all tickets, in parallel" to `/implement-spec`, labelled as running its own code review. Both reach `/pr or merge`
- [ ] In the diagram, `/implement-spec` sits in the "Requirements first" box, bug and triage arrows still go to `/implement`, and the drift check arrow points at the box
- [ ] The flow diagram still renders (manual)
- [ ] Walkthrough step 4 says when to pick each, and that `/implement-spec` reviews once at the end rather than after each ticket
- [ ] `/implement-spec` is in the list of skills only the user can start
- [ ] The `/whats-next` table's "Tickets are ready" row names `/implement-spec` as the other choice
- [ ] `/implement-spec` is no longer listed under "Matt's other skills"
- [ ] Where the trial showed `/implement-spec` behaving differently from `/implement`, the README says so
- [ ] `bash tests/templates.test.sh` passes
