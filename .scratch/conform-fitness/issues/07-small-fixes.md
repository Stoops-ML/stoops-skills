# 07: `/conform` small fixes

**What to build:** `/conform` leaves a clean tree after the ADR pass and doesn't depend on a doc its setup check never required. Spec: `../spec.md` (stories 27, 28).

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [x] The ADR pass commits the progress file when git tracks it
- [x] Filing an issue in a repo with no triage-labels doc uses the default label strings
- [x] A trial on a repo with ADRs and no triage-labels doc ends with a clean tree

## Trial notes

- 2026-12-27, in `../stoops-trial-fitness-07` (`conform-trial-setup.sh --adrs`; it writes no triage-labels doc): `conform` followed by hand, with the user's approvals assumed. Install commit, ADR commit, then a minimal reviewed `aut` that filed a bug issue and a gap issue with `Status: needs-triage`. `conform-trial-check.sh <repo> --adrs <install-commit>` passed, and `git status --porcelain` was empty after the Area commit.
- Not tried: the ADR pass's "nothing to change" commit, and an upgrade re-run (`conform-rerun-check.sh <repo> <before> adrs`, which now asks for a clean tree).
- The default label rule is in step 1 of `SKILL.md`; `draft-area.md` and `retire.md` point to it.
