# 06: Docs and release

**What to build:** A reader of the README learns that `/ticket-board` exists, what it shows, and its two flags. The repo's working notes list the new test file, and the plugin version moves up for the new skill.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: README, Plugin version; Testing Decisions; user story 44).

**Blocked by:** 05 (The page: filters and chart)

**Status:** ready-for-agent

- [x] The README has a short section on `/ticket-board`: default open view, `--all`, `--html`, the feature argument, and that the page is a snapshot rewritten on each run (prose, manual)
- [x] `docs/agents/workflow.md` lists `tests/ticket-board.test.sh` under Tests, with its run time and its filter form (`bash tests/ticket-board.test.sh blocked`)
- [x] The plugin version is bumped as for earlier new skills (compare the `Bump plugin version` commits)
- [x] `bash tests/templates.test.sh` passes if the README structure check covers the new section

## Notes

The `workflow.md` line for `tests/ticket-board.test.sh` was added early, in the retro after ticket 04 (the slow suite kept timing out without it). Check that its run time still holds once 05 and 07 land.

Implemented against 544bf7c. Worked while 05 was `ready-for-human`: its code had landed and only its browser checks were open, which the docs don't depend on.

- README: a new `## The ticket board` section after "Not sure what's next?" (default open view, `--all`, `--html` with the page path, that the page is a snapshot rewritten on each run, the feature argument), and `/ticket-board` added to the skill-name and who-starts-it lines. The prose was checked by hand against the spec and the skill.
- `tests/templates.test.sh`: the README structure check now expects seven sections, with `The ticket board` before `Matt's other skills`, and skips `ticket-board` in the check for Matt's skill names. It failed before the README change and passes after it.
- Version: 0.2.2 → 0.3.0 in its own `plugin.json`-only commit, like the earlier bumps. None of those was for a new skill alone; 0.2.0 marked a finished feature and the patch bumps marked fixes, so a new skill gets a minor bump.
- Run time: `tests/ticket-board.test.sh` took 6m46s (63 passed, 0 failed), but `drift-check.test.sh` and `whats-next-facts.test.sh` ran at the same time, so that doesn't contradict the "about five and a half minutes" in `workflow.md`. That line is unchanged. Check it again on its own once 07 lands.
- Full suite: `drift-check.test.sh` 168 passed, 0 failed. Board, facts, templates, hook-try and syntax-check tests pass.
