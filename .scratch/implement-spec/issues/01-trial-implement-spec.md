# 01: Trial `/implement-spec` with the plugin

**What to build:** A trial run of Matt's `/implement-spec` in a conformed scratch repo, to find out whether it keeps the Requirements rules before the README recommends it. Two unblocked tickets change the same Area, so the implementer subagents run in parallel and their work has to be merged.

**Blocked by:** None

**Status:** resolved

Only the user can start `/implement-spec`. To set up the repo, start from "Conventions trial" in `docs/agents/workflow.md`: `bash tests/conform-trial-setup.sh ../stoops-trial-implement-spec --reviewed` (the current conventions; `--installed` gives the old v1 ones), then a Spec and the two tickets.

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The scratch repo is ready, with the Spec, both tickets and the exact command to type written in the comments (an agent can do this)
- [x] `/implement-spec` has run to the end there (manual)
- [x] Each check's result is in the comments (manual):
  - [x] both tickets' requirements end as *implemented*, with a pass criterion, and neither was lost in the merge
  - [x] tests are named with their Requirement IDs and the code carries its Citations
  - [x] the drift check ran on the subagents' commits in their worktrees
  - [x] both tickets end as `resolved`; note where this differs from the resolve rule in the installed `CLAUDE.md` section
  - [x] `bash lib/trace-check.sh`, run from the scratch repo's root, finds no broken trace on the integration branch
- [x] Each broken rule has its own ticket, added to ticket 02's `Blocked by:` line

## Comments

**2026-12-25, setup.** `../stoops-trial-implement-spec` is built and committed. The Spec `signin-hardening` has two unblocked tickets that both change `login` and the `aut` area file, adding req-aut-003 and req-aut-004. The `/to-spec` and `/to-tickets` output was written by hand, following the installed `CLAUDE.md` rules. The two existing tests pass, the trace check is clean and the drift check allowed the setup commit.

In PowerShell:

```
cd C:\Users\tavai\Documents\stoops-trial-implement-spec
claude --plugin-dir C:\Users\tavai\Documents\stoops-skills --debug-file C:\Users\tavai\Documents\stoops-trial-implement-spec.log
```

Then in that session:

```
/mattpocock-skills:implement-spec .scratch/signin-hardening/spec.md
```

`--plugin-dir` loads this repo's working tree, so run it when no other session is halfway through a change to the hooks. The debug log is for the check that the drift check ran in the subagents' worktrees. The last step of the skill removes the worktrees, so read the results from the integration branch.

**2026-12-25, results.** The run finished on the integration branch `signin-hardening` (tip `dd454bf`). Read from the branch, the debug log and the subagent transcripts.

- **Requirements:** req-aut-003 and req-aut-004 are both *implemented* with named tests and the stories file as source. Both survived the merge.
- **Tests and Citations:** all five new tests are named with their IDs, and `login` cites both. 7 tests pass.
- **Drift check:** it ran in the worktrees. It refused `git commit -a` from all three committing subagents (two implementers and the review fixer), and each then committed without `-a`.
- **Merge conflict:** ticket 01's subagent hit one and finished it with `git commit`, which was allowed. The merge changed the Requirements file as well as source, so this does not show what ticket 03 is about.
- **Resolve:** each ticket was resolved in a follow-up commit on its own branch before the merge. The one difference from the rule ("committed (and reviewed, if you review)"): both were resolved before the code review, which runs once at the end.
- **Review:** Standards and Spec reviews ran; one finding (a gap in a test) was fixed.
- **Trace check:** clean. Worktrees and their branches were removed.

**2026-12-25, decision.** No rule counts as broken. Resolving before the review is a difference for ticket 02 to document.
