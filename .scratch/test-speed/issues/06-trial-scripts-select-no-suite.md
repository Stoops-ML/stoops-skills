# 06: Changing a trial script no longer selects every suite

**What to build:** `bash tests/all.sh --since <ref>` stays selective when a trial script changes. Today no suite's `# Covers:` header matches `tests/conform-trial-setup.sh`, `tests/conform-trial-check.sh`, `tests/conform-rerun-check.sh` or `tests/conventions-trial-seed.sh`, so a change to any of them selects every suite, `drift-check.test.sh` included. No suite runs these scripts; they are run by hand in trials, like `tests/page-check.sh`, which the runner's ignore list already covers. Their shell syntax is still checked by the pre-commit hook (`.claude/hooks/syntax-check.sh`) before each commit Claude makes.

Found while building `.scratch/conform-fitness/`: parallel builds changed these scripts, and their selective runs turned into full runs that were stopped or ran for up to 47 minutes.

**Blocked by:** None (can start immediately).

**Status:** resolved

- [x] A change to any of the four trial scripts selects only the suites that run on every selective run, and names no unmapped file
- [x] A change to one of them together with a covered file still selects that file's suites
- [x] A new script under `tests/` that no header matches and the ignore list doesn't name still selects every suite
- [x] `tests/runner.test.sh` covers the first two, and passes
- [x] The workflow doc's list of ignored files names them

## Notes

`tests/runner.test.sh` also covers the third criterion. Full run: all 10 suites passed, `drift-check.test.sh` 518 passed, 0 failed; 785 s, over the 300 s budget. No skill changed, so no trial.
