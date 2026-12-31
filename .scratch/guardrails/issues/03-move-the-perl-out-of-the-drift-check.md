# 03: Move the Perl programs out of the drift check

**What to build:** The drift check's embedded Perl programs (the command parser, the trailer check, the Area table reader and the deny writer) live in their own files beside the plugin's other shared scripts, so an agent changing one reads that one. About 730 of the hook's 1517 lines were Perl on 2026-12-31.

A pure move: behaviour, deny messages and the number of processes the hook starts stay as they are. A missing or unreadable program file blocks the commit.

Start after `fix/conventions-friction` has merged, since that branch changes the trailer check.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Each program is in its own file, and the hook holds no embedded Perl program longer than a few lines
- [x] The full drift check suite passes with no expected message changed
- [x] A case shows that a missing program file denies the commit, for each file
- [x] The test suites' `# Covers:` lines include the new files, so a selective run picks them up

## Notes

- The programs are `lib/parse-command.pl`, `lib/trailer-check.pl`, `lib/area-table.pl` and `lib/deny-json.pl`. A script compared each with the heredoc it replaced at 63732b2: identical apart from its header, which is a two-line intro plus the comments moved from the hook.
- The hook reads them into variables with the `read` builtin and still runs `perl -e`, so it starts the same processes. All four are read up front. One that is missing, unreadable or cut short (its last line isn't `# end of program`) exits 2 with a new stderr message naming it: run as a file, a missing program would exit 2 from perl, which the trailer check's caller reads as "bad trailer", and one with only its comments left would pass everything. Each variable is unset first, so an inherited one can't run in a missing file's place.
- The two "test patterns" cases now copy the whole of `lib/` into their stand-in plugin. Their expected message is unchanged.
- `tests/drift-check.test.sh`: 545 passed, 0 failed, on the finished code. The other nine suites passed in the `--since 63732b2` run; only the drift check suite changed after it. After the review fixes (74564cd), `--since 1c66a43` passed, with 553 drift check cases and 0 failed.
- Input the suite doesn't cover, tried by hand: the hook run by a relative path against another repo fails closed at `lib/paths.sh`, after its `cd`. That order predates this ticket, and `hooks.json` registers an absolute path.
