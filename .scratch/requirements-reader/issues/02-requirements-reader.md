# 02: One requirements reader, used by the requirements check and the trace check

**What to build:** A requirements reader, a Perl module that runs inside its callers' processes, that owns the file format: the Area table (code, area file, paths) and each requirement (ID, heading, retired or not, status, Statement, raw Verification value). The requirements check becomes a thin command line over it, and the trace check uses it in its own process. Neither one's behaviour changes. The trace check still splits Verification values into `test:` entries itself. See the spec (`../spec.md`).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The requirements check's modes, output, errors and exit codes are unchanged
- [x] The trace check parses neither the Area table nor requirements itself, and no longer copies blobs to disk or starts another shell to have them parsed
- [x] The trace check's findings, errors and exit codes are unchanged
- [x] The reader gives the Area table's paths as well, so the drift check can use it
- [x] An input the suites don't cover, such as an Area table with a malformed row, gives the same output before and after
- [x] Every suite that covers the requirements check or the trace check names the reader in its coverage header
- [x] `bash tests/all.sh --since <base>` passes with no expectation changed

## Trial notes

- **Before and after, on inputs the suites don't cover** (followed by hand with a throwaway script): the requirements check and the trace check from `181b786` and from this work gave the same stdout, stderr and exit code in all 47 runs. Inputs: an Area table with CRLF endings, rows with too few cells, an upper-case code, a row with no leading pipe or no closing pipe, an empty File cell, a repeated code, an escaped pipe, another table above it and a row outside `## Areas`; area files with a BOM, an empty file, mixed line endings, repeated IDs, repeated `- Status:` lines and no final newline; a missing file and a directory given as a file; a bad heading or a NUL byte after a two-"shall" requirement, in the working tree, in the tree and in a base only; no Areas table; no area files.
- The paths `ReqReader::areas` returns have no caller yet, so nothing runs them until ticket 03.
- `drift-check.test.sh` and `hook-try.test.sh` name the reader through their `lib/*.pl` pattern.
- `bash tests/all.sh --since 181b786`: 8 suites pass; `drift-check.test.sh` 553 passed, 0 failed.
- After review: the trace check now turns backslashes in its own script path into slashes, as the requirements check does. Before, it couldn't find its `lib/` files when named that way from outside `lib/`. The new `invocation:` case exercises backslashes only on Windows; elsewhere it runs the usual path.
