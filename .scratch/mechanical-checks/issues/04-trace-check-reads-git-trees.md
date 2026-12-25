# 04: The trace check reads git trees

Status: ready-for-agent

**What to build:** The hook hands the trace check two trees instead of building two checkouts, and the trace check decides which changed files matter.

**Blocked by:** None (can start immediately)

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The trace check accepts a git tree, and still reads the working tree for `/conform`
- [ ] The hook makes no checkout
- [ ] Removing or renaming a test that a Verification names is denied, also in a file such as `AuthTest.java` that matches no test pattern
- [ ] Matching paths against patterns, and the rule for what an area file is, each live in one place
- [ ] `.drift-ignore` comes from `HEAD` when the hook asks
- [ ] CRLF files and `.gitattributes` give the same findings on every OS as before
- [ ] A commit that stages a test on a generated 5,000-file repo is timed before and after (before: about 22 s)
- [ ] The drift check suite is timed before and after, run on its own, and `docs/agents/workflow.md` gives the new time
- [ ] `bash tests/all.sh` passes
