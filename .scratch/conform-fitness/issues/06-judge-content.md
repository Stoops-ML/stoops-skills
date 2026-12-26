# 06: `/conform` judges content, not labels

**What to build:** The retire step no longer deletes intent because an ID matched, and drafting no longer marks a requirement *implemented* because a test's name sounds right. Spec: `../spec.md` (stories 21-24).

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] A doc section is covered only when the requirements it maps to state what it says; a shared Legacy ID only finds candidates
- [ ] Each section-to-requirement match is shown, and a shortfall is treated as uncovered
- [ ] A test counts as coverage only when its body asserts the behaviour
- [ ] Tests that don't are listed for review
- [ ] The trial fixture has a section its requirement only partly states and a hollow test with a convincing name, and the checkers confirm both are caught
