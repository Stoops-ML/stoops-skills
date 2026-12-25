# 05: `.drift-ignore` excludes test fixtures from the ID scan

Status: ready-for-agent

**What to build:** A test fixture holding a made-up Requirement ID can be committed once `.drift-ignore` lists it.

**Blocked by:** 04

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] First reproduce the refusal; it was reported by a review probe and not rerun
- [ ] A test file that `.drift-ignore` matches is not scanned for IDs
- [ ] A file a Verification names is still scanned
- [ ] The README and the trace check's header say so
- [ ] `bash tests/all.sh --since <base>` passes
