# 01: Drift check reads its default test-file patterns from one shared place

**What to build:** Prefactor for the trace check. The drift check's default test-file patterns (the `# Tests` group of its default exempt list: `test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`) move to one shared place under `lib/` that both `hooks/drift-check.sh` and the trace check (02) can load. The hook's behaviour doesn't change: the same files are exempt, and the lockfile, docs and plumbing patterns stay where they are. Runtime limits are the drift check's (bash, git, coreutils, perl).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The test-file patterns are written once in the repo; the hook loads them rather than listing its own copy (manual: grep for `__tests__/`)
- [ ] Existing `tests/drift-check.test.sh` cases pass unedited; give the pass count in the notes
- [ ] A new case covers an input the existing cases don't: a `*.spec.*` file in a nested directory is still exempt (`tests/drift-check.test.sh`)
- [ ] The hook fails closed when the shared patterns can't be loaded: a missing or unreadable file denies, not allows (`tests/drift-check.test.sh`)
- [ ] `tests/syntax-check.test.sh` passes
