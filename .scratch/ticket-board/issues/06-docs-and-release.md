# 06: Docs and release

**What to build:** A reader of the README learns that `/ticket-board` exists, what it shows, and its two flags. The repo's working notes list the new test file, and the plugin version moves up for the new skill.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: README, Plugin version; Testing Decisions; user story 44).

**Blocked by:** 05 (The page: filters and chart)

**Status:** ready-for-agent

- [ ] The README has a short section on `/ticket-board`: default open view, `--all`, `--html`, the feature argument, and that the page is a snapshot rewritten on each run (prose, manual)
- [x] `docs/agents/workflow.md` lists `tests/ticket-board.test.sh` under Tests, with its run time and its filter form (`bash tests/ticket-board.test.sh blocked`)
- [ ] The plugin version is bumped as for earlier new skills (compare the `Bump plugin version` commits)
- [ ] `bash tests/templates.test.sh` passes if the README structure check covers the new section

## Notes

The `workflow.md` line for `tests/ticket-board.test.sh` was added early, in the retro after ticket 04 (the slow suite kept timing out without it). Check that its run time still holds once 05 and 07 land.
