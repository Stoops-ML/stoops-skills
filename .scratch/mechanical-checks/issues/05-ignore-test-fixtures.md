# 05: `.drift-ignore` excludes test fixtures from the ID scan

Status: ready-for-agent

**What to build:** A test fixture holding a made-up Requirement ID can be committed once `.drift-ignore` lists it.

**Blocked by:** 04

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] First reproduce the refusal; it was reported by a review probe and not rerun
- [x] A test file that `.drift-ignore` matches is not scanned for IDs
- [x] A file a Verification names is still scanned
- [x] The README and the trace check's header say so
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- **Reproduced first.** In a scratch repo with `tests/fixtures/` in `HEAD`'s `.drift-ignore`, staging `tests/fixtures/sample.txt` holding `req-aut-999` was denied (`tests/fixtures/sample.txt: req-aut-999: undefined`), and `lib/trace-check.sh` on the working tree reported the same. With the change both pass (`hook-try.sh` prints `allow`).
- **As before.** `.drift-ignore` still comes from `HEAD` when the hook asks, so the `.drift-ignore` line is committed before the fixture. A fixture that a `test:` Verification names is scanned, a retired requirement's too.
- **Tests.** The first `trace-check.test.sh` case was seen failing before the fix. The Verification-named, git-tree and `drift-check.test.sh` cases were added after it and passed on their first run.
- **Run.** `bash tests/all.sh --since 3b57432`: the 8 selected suites pass (`drift-check.test.sh` 399 passed, 0 failed), 587 s, over the 120 s selective budget since the drift check and trace check suites are selected. No separate full run.
