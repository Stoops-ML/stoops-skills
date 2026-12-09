# 01: Requirements check script counts "shall" per Statement

**What to build:** `lib/req-check.sh`, as in the spec's Implementation Decisions. Given area-file paths, it prints one line per requirement whose Statement has more than one whole-word, case-insensitive "shall" (`<file>: <req-id>: <n> "shall"s`) and exits 1; prints nothing and exits 0 when there are none; exits 2 on an error. The `Statement` glossary entry is already committed.

**Blocked by:** none

**Status:** ready-for-agent

- [x] The issue's sentence ("The parser shall not mutate its inputs and shall have no side effects other than logging.") is reported with count 2, and the script exits 1 (`tests/req-check.test.sh`)
- [x] A Statement wrapped over two lines with `SHALL` and `Shall` is reported (same test)
- [x] Not reported: a single "shall"; a retired `### ~~req-…~~` requirement with two; "shall" in an attribute line or in the file's header and scope; "marshall" and "shallow" (same test)
- [x] Several files in one call: each finding names its own file (same test)
- [x] A missing file exits 2 and prints to stderr; an empty area file (header, no requirements) exits 0. Each of these negative cases first asserts the file it reads exists, or deliberately doesn't (same test)
- [x] A CRLF area file gives the same result as its LF copy (same test)
- [x] `tests/syntax-check.test.sh` and `bash tests/all.sh` pass

## Notes

Fixture from the diagnosis: the throwaway counter and fixture used to confirm the approach are described in the spec's Diagnosis section; rebuild them as test cases, don't copy the throwaway.

## Trial notes

- Built test-first at the script's command line, the seam the spec names (`tests/req-check.test.sh`, 14 cases).
- Added beyond the criteria: a directory argument exits 2 (it first read as "no findings", failing open), and a `### req-` heading with no `: ` after the ID exits 2. Any perl exit other than 0 or 1 becomes 2.
- The CRLF fixture's check counts CR bytes with `tr`: Git Bash's `grep` ignores CR, so `grep $'\r$'` never matches.
- No trial needed: this ticket adds a script and its test, not a skill.
- Full suite: every suite passed; `drift-check.test.sh` 168 passed, 0 failed.
