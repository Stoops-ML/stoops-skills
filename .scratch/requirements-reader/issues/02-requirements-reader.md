# 02: One requirements reader, used by the requirements check and the trace check

**What to build:** A requirements reader, a Perl module that runs inside its callers' processes, that owns the file format: the Area table (code, area file, paths) and each requirement (ID, heading, retired or not, status, Statement, raw Verification value). The requirements check becomes a thin command line over it, and the trace check uses it in its own process. Neither one's behaviour changes. The trace check still splits Verification values into `test:` entries itself. See the spec (`../spec.md`).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The requirements check's modes, output, errors and exit codes are unchanged
- [ ] The trace check parses neither the Area table nor requirements itself, and no longer copies blobs to disk or starts another shell to have them parsed
- [ ] The trace check's findings, errors and exit codes are unchanged
- [ ] The reader gives the Area table's paths as well, so the drift check can use it
- [ ] An input the suites don't cover, such as an Area table with a malformed row, gives the same output before and after
- [ ] Every suite that covers the requirements check or the trace check names the reader in its coverage header
- [ ] `bash tests/all.sh --since <base>` passes with no expectation changed
