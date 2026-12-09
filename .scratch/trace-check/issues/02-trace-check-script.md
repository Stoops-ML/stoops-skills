# 02: Trace check script reports every broken trace

**What to build:** `lib/trace-check.sh`, as in the spec's Implementation Decisions (Script and Directions 1–3). Run from a repo root, it reads `docs/requirements/` and the tracked test files and prints one line per broken **Trace**, `<file>: <req-id>: <reason>` (`<file>` is the area file for directions 1 and 2, the test file for direction 3). Exits 1 when there is any finding, 0 when none, 2 on an error. It reads references only and never runs a test (ADR 0001). It reuses `lib/req-check.sh`'s requirement-heading rules (extend req-check with a mode, as `--statements` was added, rather than copying them) and the test-file patterns from 01.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Direction 1: a `test:` Verification whose file isn't tracked, or whose test name isn't an exact substring of that file, is reported; one whose name appears only in a comment is not. Applies whatever the status; retired requirements are skipped (`tests/trace-check.test.sh`)
- [x] Direction 1: the name is everything between the first `"` after the path and the last `"` on the line, so a name containing `"` resolves; a Verification line of the wrong shape is a `cannot parse Verification` finding, not an error (same test)
- [x] Direction 2: an `implemented` requirement with `test: TBD`, no Verification, or an unparseable method is reported; `inspection`, `analysis` and `demonstration` are not; a `test: TBD` on a requirement that isn't `implemented` is not (same test)
- [x] Direction 3: a Requirement ID in a test file whose area code isn't in the README's Areas table, or whose number isn't in that area's file, is `undefined`; one naming a retired requirement is `retired` (same test)
- [x] Direction 3 reads tracked files matching the shared test patterns plus every file a `test:` Verification names. Not read: an untracked test file, a doc, an ADR, a story, a ticket, and a file `.drift-ignore` lists that matches no test pattern. Legacy IDs are not checked (same test)
- [x] A clean repo exits 0 with no output; several findings across files each name their own file (same test)
- [x] Errors exit 2 with a reason on stderr: not in a git repo, no `docs/requirements/README.md`, an area file req-check can't parse. Each negative case first asserts the condition it relies on (same test)
- [x] A CRLF area file and a CRLF test file give the same result as their LF copies (same test)
- [x] `tests/req-check.test.sh` (for any new req-check mode) and `tests/syntax-check.test.sh` pass; `docs/agents/workflow.md` § Tests lists the new suite

## Notes

- `lib/req-check.sh` gains `--attributes`: for every requirement, live or retired, NUL-terminated `<file>`, `<id>`, `live`|`retired` (its heading), and its first `- Status:` and `- Verification:` values (empty when missing). Attribute lines count from `- Status:` to the next heading, so a `- Verification:` inside a Statement or under a non-requirement heading isn't read. The "shall" finding line is now printed only in the findings mode, so `--attributes` output stays pure NUL-terminated fields.
- `lib/trace-check.sh` reads area files, the README and test-file contents from the **working tree** (so `/conform`'s unstaged draft can be checked, ticket 04); "tracked" means listed by `git ls-files`. For ticket 03, the hook has to run it on a materialized tree for each side (for example a scratch repo per side, populated with `git --work-tree=<dir> checkout-index -a` for the index and `git archive`/`read-tree` for the base), since a plain run sees the working tree.
- Findings print area-file findings first (by file, in requirement order), then test-file findings (by path, each ID once per file in order of first appearance). Reasons: `<path> is not a tracked file` (also for a tracked file deleted from disk), `no test "<name>" in <path>`, `cannot parse Verification`, `implemented with test: TBD`, `implemented with Verification: TBD` (a bare `TBD`), `implemented with no Verification`, `undefined`, `retired`.
- Choices the spec left open: retired also covers a live heading with `Status: retired`; an empty `- Verification:` counts as missing; the README's File cell may be a plain name or a `[x](x)` link; an ID is matched as `req-[a-z]{3}-[0-9]+` not preceded by a letter or digit and not followed by a digit (so `prereq-aut-055` isn't one), compared as an exact string (`req-aut-1` doesn't name `req-aut-001`). A retired Area (marked in the table) gets no special case: an ID in it resolves against its file if that still exists, else `undefined`.
- Tests: `tests/trace-check.test.sh` (new, about 20 s) and the `--attributes` cases in `tests/req-check.test.sh`, each written red first. `tests/all.sh` passed every suite (`drift-check.test.sh`: 183 passed, 0 failed; not touched by this ticket).
