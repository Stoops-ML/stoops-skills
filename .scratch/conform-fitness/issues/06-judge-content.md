# 06: `/conform` judges content, not labels

**What to build:** The retire step no longer deletes intent because an ID matched, and drafting no longer marks a requirement *implemented* because a test's name sounds right. Spec: `../spec.md` (stories 21-24).

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [x] A doc section is covered only when the requirements it maps to state what it says; a shared Legacy ID only finds candidates
- [x] Each section-to-requirement match is shown, and a shortfall is treated as uncovered
- [x] A test counts as coverage only when its body asserts the behaviour
- [x] Tests that don't are listed for review
- [x] The trial fixture has a section its requirement only partly states and a hollow test with a convincing name, and the checkers confirm both are caught

## Trial notes

- Both trials, 2026-12-27, followed by hand by the agent that wrote the skill text, so they check the fixture and the checkers more than how a fresh agent reads the wording. Showing each match, and showing the list of tests for review, are manual (chat output).
- Drafting, in `../stoops-trial-fitness-06-draft` (install written by hand, then `draft-area.md` for `aut`): `conform-trial-check.sh` passed. With a hollow test put on a Verification it failed, naming the test.
- Retire, in `../stoops-trial-fitness-06-retire` (`--reviewed --legacy`; AUTH-12 discarded, AUTH-13 kept as `req-aut-003`, AUTH-14 as an ADR): `conform-rerun-check.sh … retire` passed. On a run that counted AUTH-13 as covered it failed (`AUTH-13 became neither an ADR nor a requirement`).
- In the `--reviewed` fixture, `req-aut-002` now only formats the audit entry, so it states part of AUTH-13. `tests/test_auth.py` gained a hollow test that calls `login`, and one test that does assert its behaviour, as the positive case.
- The verification-gaps issue now also lists the tests that don't assert their behaviour (and is filed when there are only those), which gives the drafting checker something on disk to read.
- AUTH-12 (5 failures in the doc, 3 in the code and requirement) is now a shortfall too: a requirement that states a value differently doesn't cover the section.
- Tests: `templates`, `req-check`, `syntax-check` and `ticket-board` suites. `drift-check.test.sh` not run: the hook is unchanged.
