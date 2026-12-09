# 02: Trace check script reports every broken trace

**What to build:** `lib/trace-check.sh`, as in the spec's Implementation Decisions (Script and Directions 1–3). Run from a repo root, it reads `docs/requirements/` and the tracked test files and prints one line per broken **Trace**, `<file>: <req-id>: <reason>` (`<file>` is the area file for directions 1 and 2, the test file for direction 3). Exits 1 when there is any finding, 0 when none, 2 on an error. It reads references only and never runs a test (ADR 0001). It reuses `lib/req-check.sh`'s requirement-heading rules (extend req-check with a mode, as `--statements` was added, rather than copying them) and the test-file patterns from 01.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Direction 1: a `test:` Verification whose file isn't tracked, or whose test name isn't an exact substring of that file, is reported; one whose name appears only in a comment is not. Applies whatever the status; retired requirements are skipped (`tests/trace-check.test.sh`)
- [ ] Direction 1: the name is everything between the first `"` after the path and the last `"` on the line, so a name containing `"` resolves; a Verification line of the wrong shape is a `cannot parse Verification` finding, not an error (same test)
- [ ] Direction 2: an `implemented` requirement with `test: TBD`, no Verification, or an unparseable method is reported; `inspection`, `analysis` and `demonstration` are not; a `test: TBD` on a requirement that isn't `implemented` is not (same test)
- [ ] Direction 3: a Requirement ID in a test file whose area code isn't in the README's Areas table, or whose number isn't in that area's file, is `undefined`; one naming a retired requirement is `retired` (same test)
- [ ] Direction 3 reads tracked files matching the shared test patterns plus every file a `test:` Verification names. Not read: an untracked test file, a doc, an ADR, a story, a ticket, and a file `.drift-ignore` lists that matches no test pattern. Legacy IDs are not checked (same test)
- [ ] A clean repo exits 0 with no output; several findings across files each name their own file (same test)
- [ ] Errors exit 2 with a reason on stderr: not in a git repo, no `docs/requirements/README.md`, an area file req-check can't parse. Each negative case first asserts the condition it relies on (same test)
- [ ] A CRLF area file and a CRLF test file give the same result as their LF copies (same test)
- [ ] `tests/req-check.test.sh` (for any new req-check mode) and `tests/syntax-check.test.sh` pass; `docs/agents/workflow.md` § Tests lists the new suite
