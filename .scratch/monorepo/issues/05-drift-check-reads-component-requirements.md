# 05: The drift check reads Component Requirements

**What to build:** A commit in a monorepo answers for every Area it touches, whichever Component declares it. Each Component's requirements README holds its Area table, with `Paths` relative to the Component; the root README switches the workflow on. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The drift check reads the root's and every conformed Component's Area table through the one requirements reader, as one set
- [ ] `Paths` in a Component's table are relative to the Component, and an Area can't claim a file outside it
- [ ] A file belongs to its nearest conformed Component; a Component without a requirements README counts as part of the one above, or the root
- [ ] The root's Areas may own code outside every Component
- [ ] Each Area a commit touches answers with its own area file or a trailer, across Components
- [ ] A commit that leaves a Component's `Paths` stale, or moves a file out of an Area to an unclaimed path, is denied
- [ ] A `restored` or `unchanged (xxx)` trailer finds its Area or requirement in any Component
- [ ] An Area code used in two tables denies the commit, naming both
- [ ] The "shall" count covers Component area files
- [ ] A Component table that can't be read or parsed denies the commit with the reason, and never reads as allow
- [ ] A repo with no Components is allowed and denied as before, with the same messages
- [ ] The commit path starts no more processes per added Component, and the drift check suite gives the case
- [ ] An ADR records Requirements per Component with one install per repo, against a single root folder
- [ ] The glossary's Requirements and Area entries agree with it
- [ ] `bash tests/all.sh --since <base>` passes
