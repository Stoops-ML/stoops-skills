# 11: A re-run adds Components and moves a root-only install

**What to build:** A repo can grow into Components. A `/conform` re-run offers new ones, and offers to move each Area of a root-only install into the Component its paths are in, without changing any Requirement ID. See `.scratch/monorepo/spec.md`.

**Blocked by:** 09

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A re-run offers each Component not yet conformed, and writes nothing without approval
- [ ] The move shows each Area with its target Component before writing
- [ ] An Area spanning two Components is shown for the user to split or leave at the root
- [ ] Area files move with their Requirement IDs, and `Paths`, `test:` paths, `Source:` paths and ignore patterns are rewritten relative to the Component
- [ ] The move commits as a whole, the drift check allows it, and the trace check is as clean after as before
- [ ] A move cut short can be resumed by a later run
- [ ] A declined move leaves the repo working as a root-only install
- [ ] The trial script moves a root-only scratch monorepo, and the trial is noted
- [ ] `bash tests/all.sh --since <base>` passes
