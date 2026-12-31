# 06: Unclaimed files and exemptions

**What to build:** A changed source file that no Area claims is vouched for only by its own Component's Requirements, and a user no longer writes ignore entries for each Component's tickets and docs. See `.scratch/monorepo/spec.md`.

**Blocked by:** 05

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] An unclaimed source file is satisfied only by an area file of its nearest conformed Component, or a root one when it is in none, and the deny message says which
- [ ] `.scratch/` at any depth is exempt
- [ ] Each conformed Component's `docs/` is exempt, and a `docs/` folder elsewhere, such as inside source, is not
- [ ] Each Component's drift ignore file applies, with patterns relative to the Component, read from the last commit, and can't exempt anything outside the Component
- [ ] The workflow still switches on, and the install commit still passes, when Components are installed with it
- [ ] `bash tests/all.sh --since <base>` passes
