# 05: Share the refresh hook's rewrite

**What to build:** A refactor that changes no behaviour: what the refresh hook knows about noticing a change and rewriting the page (what counts as changed, the one-rewrite claim, the give-up time, the failure record) moves to `lib/`, so that the watcher can use the same rules.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The hook uses the shared code, and `tests/board-refresh.test.sh` passes with its cases unchanged.
- [ ] `tests/ticket-perf.test.sh` passes with its bounds unchanged.
- [ ] A case the suite didn't have before covers a repo whose path holds a space and a non-ASCII character, and passes before and after the move.
- [ ] The `# Covers:` headers of the suites that run the hook name the new file.
