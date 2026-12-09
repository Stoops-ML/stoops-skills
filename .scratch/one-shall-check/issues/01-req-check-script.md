# 01: Requirements check script counts "shall" per Statement

**What to build:** `lib/req-check.sh`, as in the spec's Implementation Decisions. Given area-file paths, it prints one line per requirement whose Statement has more than one whole-word, case-insensitive "shall" (`<file>: <req-id>: <n> "shall"s`) and exits 1; prints nothing and exits 0 when there are none; exits 2 on an error. The `Statement` glossary entry is already committed.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] The issue's sentence ("The parser shall not mutate its inputs and shall have no side effects other than logging.") is reported with count 2, and the script exits 1 (`tests/req-check.test.sh`)
- [ ] A Statement wrapped over two lines with `SHALL` and `Shall` is reported (same test)
- [ ] Not reported: a single "shall"; a retired `### ~~req-…~~` requirement with two; "shall" in an attribute line or in the file's header and scope; "marshall" and "shallow" (same test)
- [ ] Several files in one call: each finding names its own file (same test)
- [ ] A missing file exits 2 and prints to stderr; an empty area file (header, no requirements) exits 0. Each of these negative cases first asserts the file it reads exists, or deliberately doesn't (same test)
- [ ] A CRLF area file gives the same result as its LF copy (same test)
- [ ] `tests/syntax-check.test.sh` and `bash tests/all.sh` pass

## Notes

Fixture from the diagnosis: the throwaway counter and fixture used to confirm the approach are described in the spec's Diagnosis section; rebuild them as test cases, don't copy the throwaway.
