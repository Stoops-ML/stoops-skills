# 02: README shows both build routes

**What to build:** The README presents `/implement-spec` in the main flow as the alternative to `/implement`. The diagram matters most, since readers are more likely to look at it than read the text.

**Blocked by:** 01 (the trial). If the trial finds a broken Requirements rule, this also waits for its fix.

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The flow diagram branches after `/to-tickets`: "one ticket at a time" to `/implement`, then `/code-review`; "all tickets, in parallel" to `/implement-spec`, labelled as running its own code review. Both reach `/pr or merge`
- [x] In the diagram, `/implement-spec` sits in the "Requirements first" box, bug and triage arrows still go to `/implement`, and the drift check arrow points at the box
- [x] The flow diagram still renders (manual)
- [x] Walkthrough step 4 says when to pick each, and that `/implement-spec` reviews once at the end rather than after each ticket
- [x] `/implement-spec` is in the list of skills only the user can start
- [x] The `/whats-next` table's "Tickets are ready" row names `/implement-spec` as the other choice
- [x] `/implement-spec` is no longer listed under "Matt's other skills"
- [x] Where the trial showed `/implement-spec` behaving differently from `/implement`, the README says so
- [x] `bash tests/templates.test.sh` passes

## Comments

**2026-12-25, implementation.** `README.md` only. Requirements first: no change. A throwaway script (not committed, since diagram and prose criteria are manual here) checked the diagram edges, the user-only list, the `/whats-next` row and the removed list entry: red before the edit, green after. `bash tests/templates.test.sh` passes.

- **Render:** the diagram was rendered with mermaid 11 (from jsDelivr) in headless Chrome and the screenshot read: the branch, both paths to `/pr or merge`, and the drift check arrow ending on the box are as described. GitHub's own renderer was not checked.
- **Differences from `/implement`:** the README states the two the trial showed: one review at the end, and tickets `resolved` before it. It also says the subagents follow the `CLAUDE.md` rules, which the trial showed.

