# 01: Trial `/implement-spec` with the plugin

**What to build:** A trial run of Matt's `/implement-spec` in a conformed scratch repo, to find out whether it keeps the Requirements rules before the README recommends it. Two unblocked tickets change the same Area, so the implementer subagents run in parallel and their work has to be merged.

**Blocked by:** None

**Status:** ready-for-human

Only the user can start `/implement-spec`. To set up the repo, start from "Conventions trial" in `docs/agents/workflow.md`: `bash tests/conform-trial-setup.sh ../stoops-trial-implement-spec --installed`, then the `aut` area file, a Spec and the two tickets.

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The scratch repo is ready, with the Spec, both tickets and the exact command to type written in the comments (an agent can do this)
- [ ] `/implement-spec` has run to the end there (manual)
- [ ] Each check's result is in the comments (manual):
  - [ ] both tickets' requirements end as *implemented*, with a pass criterion, and neither was lost in the merge
  - [ ] tests are named with their Requirement IDs and the code carries its Citations
  - [ ] the drift check ran on the subagents' commits in their worktrees
  - [ ] both tickets end as `resolved`; note where this differs from the resolve rule in the installed `CLAUDE.md` section
  - [ ] `bash lib/trace-check.sh`, run from the scratch repo's root, finds no broken trace on the integration branch
- [ ] Each broken rule has its own ticket, added to ticket 02's `Blocked by:` line
