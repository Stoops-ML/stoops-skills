# 02: Let a repo's own rule say when a ticket is resolved

**What to build:** Rule 7 of the installed section keeps its default, a ticket set to `Status: resolved` in a follow-up commit after the review, but gives way to a repo whose own instructions say otherwise. Today it says "This rule is the resolve procedure for every ticket", so a repo that resolves a ticket in the commit that delivers it has to contradict it elsewhere in the same file.

TAVAI does: its commit hook accepts a commit whose subject delivers a ticket only when that ticket is already resolved with every box ticked. Its `CLAUDE.md` therefore ends a bullet with "This wins over rule 7 of 'Stoops skills: Requirements'", and Claude reads both in every session.

Only the moment of resolving gives way. The review stays mandatory, runs once after the commit, and its findings are fixed in a follow-up commit, in every repo.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Rule 7 says that a repo's own instruction on when a ticket is resolved wins over the follow-up commit, which is what happens when there is none
- [x] With such an instruction, rule 7 still has Claude review after committing and fix the findings in a follow-up commit
- [x] The default is unchanged in a repo with no instruction of its own
- [x] Rule 7 is no longer than it is now
- [x] `tests/templates.test.sh` checks the new wording and passes
- [x] The format version is bumped everywhere it is recorded, so a `/conform` re-run upgrades conformed repos
- [x] The README, where it describes resolving a ticket, agrees with the rule

After the release, a `/conform` re-run in TAVAI brings the rule in, and TAVAI can drop its "This wins over rule 7" sentence. That is TAVAI's change, not this ticket's.

## Notes

- After review, the original default sentences were kept and only the override added: the first wording made `/implement-spec` tickets wait for the integration review.
- Rule 7 went from 1480 to 1473 characters. The format is v14, and the v13 text is frozen in `tests/fixtures/`.
- Criteria 2 and 3 were checked by reading the wording; no `/conform` upgrade or review trial was run.
- Full suite on 2026-12-31: all 10 suites passed (`drift-check.test.sh`: 529 passed, 0 failed), in 954 s, over the 300 s budget.
