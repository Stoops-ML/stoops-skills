# 01: Review stops flagging `/conform`'s own output

**What to build:** In a conformed repo, `/code-review` no longer raises findings on what `/conform` and the retire step produce: pinned sources of deleted docs, existing test names without a Requirement ID, and *approved* requirements for untested behaviour. A second `Source:` and a bug fix with no ticket get defined formats. The format version goes up, so conformed repos pick the changes up. Spec: `../spec.md` (stories 18-20, 25, 26).

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] A `<path> @ <sha>` source that `git show` can read is not flagged; one it can't read is
- [ ] A Requirement ID is demanded only in the names of tests added in the range, whatever the `Source:`
- [ ] An *approved* requirement is flagged as unimplemented only when its code also lands in the range
- [ ] The requirements format says a second source is appended to the same `Source:` line after `; `
- [ ] A bug fix with no ticket writes `fix: <one-line description>`, and the path-exists review rule skips it
- [ ] The format version is raised, a frozen copy of the previous version's text is kept for upgrade trials, and the templates suite passes
- [ ] A conventions trial raises the seeded faults and none of the cases that must not be flagged
