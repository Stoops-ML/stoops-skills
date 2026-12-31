# 02: The page groups by Component

**What to build:** On the Ticket board's page, a developer can see what is left in each Component: Features are grouped by Component, and filtering, searching, the address and the Spec and map links all work by Component as well as Feature. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] Features are grouped under their Component, root first, in the sidebar and the main list
- [ ] A Component can be ticked or unticked as a whole, and each Feature on its own
- [ ] Search matches a Component's name
- [ ] Reload and Back keep the view, and an address naming an unknown Component or Feature behaves as unknown values do today
- [ ] A repo with no Components shows the page as it looks today
- [ ] `bash tests/page-check.sh` covers these with a repo of several Components, including a nested one and a repeated Feature name, and passes (run by hand)
- [ ] `bash tests/all.sh --since <base>` passes
