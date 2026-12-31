# 12: End-to-end trial and README

**What to build:** Monorepo support is tried as a whole and documented. See `.scratch/monorepo/spec.md`.

**Blocked by:** 02, 04, 10, 11

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] On a scratch monorepo: install, draft an Area, commit code that the drift check denies and then allows, and see the board and page across Components; the trial notes say what was run (manual)
- [ ] The README says what a Component is and how the board and `/conform` treat one, and `bash tests/templates.test.sh` passes
- [ ] `docs/agents/trials.md` says how to run the monorepo trials
- [ ] `bash tests/all.sh --since <base>` passes
