# 01: Drift check reads its default test-file patterns from one shared place

**What to build:** Prefactor for the trace check. The drift check's default test-file patterns (the `# Tests` group of its default exempt list: `test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`) move to one shared place under `lib/` that both `hooks/drift-check.sh` and the trace check (02) can load. The hook's behaviour doesn't change: the same files are exempt, and the lockfile, docs and plumbing patterns stay where they are. Runtime limits are the drift check's (bash, git, coreutils, perl).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] The test-file patterns are written once in the repo; the hook loads them rather than listing its own copy (manual: grep for `__tests__/`)
- [x] Existing `tests/drift-check.test.sh` cases pass unedited; give the pass count in the notes
- [x] A new case covers an input the existing cases don't: a `*.spec.*` file in a nested directory is still exempt (`tests/drift-check.test.sh`)
- [x] The hook fails closed when the shared patterns can't be loaded: a missing or unreadable file denies, not allows (`tests/drift-check.test.sh`)
- [x] `tests/syntax-check.test.sh` passes

## Notes

- The patterns live in `lib/test-patterns.gitignore` (gitignore syntax, read as data, never sourced). The hook reads it into `DEFAULT_EXEMPT` under `# Tests`, with `\r` stripped so a CRLF checkout matches the same files. A missing, unreadable or empty file is denied with "Drift check can't read its test-file patterns (lib/test-patterns.gitignore in the plugin). Reinstall the plugin."
- `git grep __tests__` outside `.scratch/` finds no other copy of the list: only the README's user-facing list, the test fixture paths in `tests/drift-check.test.sh`, and the `templates.test.sh` guard that `/conform` doesn't copy the list. The `conform` skill still points at `DEFAULT_EXEMPT` in the hook, whose comment names the shared file.
- `tests/drift-check.test.sh`: 183 passed, 0 failed (the 180 existing cases unedited, plus the nested `*.spec.*` case and the missing and unreadable cases). The two fail-closed cases were checked red against the old hook (they allowed the commit). The full `tests/all.sh` run passed, including `syntax-check.test.sh`.
- Review (`dedd110..adeab59`): there were no hard violations. The follow-up commit points the `conform` skill's four `DEFAULT_EXEMPT` references (`SKILL.md`, `no-source.md`, `rerun.md`, `retire.md`) at `lib/test-patterns.gitignore` too, adds a `templates.test.sh` guard for `SKILL.md` and `no-source.md`, and renames the path variable to `TEST_PATTERNS_FILE`. Accepted as is: the README's user-facing copy of the list, and the empty-file deny (fails closed, untested). For ticket 02: the file is plain gitignore data, so the trace check needs its own matcher (the hook's `git check-ignore --no-index` in an empty scratch repo is the pattern to copy).
