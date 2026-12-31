# 07: The trace check covers Components

**What to build:** Traces and Citations resolve across a monorepo, with the paths in a Component's area files written relative to the Component. See `.scratch/monorepo/spec.md`.

**Blocked by:** 05

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] `test:` paths and `Source:` paths in a Component's area files resolve from the Component
- [ ] A Citation or a test may cite a requirement of any Component
- [ ] A Requirement ID defined in two Components is a finding naming both
- [ ] `.scratch/` at any depth and each conformed Component's `docs/` are not read for Citations, and each Component's drift ignore file applies
- [ ] The requirements check accepts a Component's area file
- [ ] Both checks give the same answer from any folder of the repo
- [ ] The drift check's run of the trace check on a commit covers Components
- [ ] A repo with no Components gets the same output as before
- [ ] `bash tests/all.sh --since <base>` passes
