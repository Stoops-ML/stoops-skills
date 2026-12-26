# 07: `/conform` small fixes

**What to build:** `/conform` leaves a clean tree after the ADR pass and doesn't depend on a doc its setup check never required. Spec: `../spec.md` (stories 27, 28).

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] The ADR pass commits the progress file when git tracks it
- [ ] Filing an issue in a repo with no triage-labels doc uses the default label strings
- [ ] A trial on a repo with ADRs and no triage-labels doc ends with a clean tree
