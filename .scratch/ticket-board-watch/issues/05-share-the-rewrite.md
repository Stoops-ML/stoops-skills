# 05: Share the refresh hook's rewrite

**What to build:** A refactor that changes no behaviour: what the refresh hook knows about noticing a change and rewriting the page (what counts as changed, the one-rewrite claim, the give-up time, the failure record) moves to `lib/`, so that the watcher can use the same rules.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] The hook uses the shared code, and `tests/board-refresh.test.sh` passes with its cases unchanged.
- [x] `tests/ticket-perf.test.sh` passes with its bounds unchanged.
- [x] A case the suite didn't have before covers a repo whose path holds a space and a non-ASCII character, and passes before and after the move.
- [x] The `# Covers:` headers of the suites that run the hook name the new file.

## Comments

- The shared code is `lib/board-rewrite.sh`. A caller `cd`s to the root of a repo that has a page, then uses `changed` and `rewrite`; it also sets `page`. `BOARD_REFRESH_GIVE_UP` still shortens the give-up time. The at-most-5-rewrites loop stays in the hook.
- `rewrite` now discards the board script's output itself, so a watcher gets the same silence the hook gets from its `exec`.
- New case "event: a repo whose path holds a space and a non-ASCII character": passed on the hook before the move and after it.
- `tests/board-refresh.test.sh`: no existing case changed. Its `# Covers:` line names the new file, and its `stand_in` helper copies `lib/` beside `hooks/` into the plugin copy. `tests/page-check.py` `fail_update` copies the new file too.
- `bash tests/all.sh --since a2886e4`: 5 of 10 suites passed (board-refresh 44 cases, ticket-perf 10 with bounds unchanged, ticket-board 105, req-check, syntax-check). `bash tests/page-check.sh live`: all passed. The full run and the other page-check groups were not run.
