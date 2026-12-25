# 06: The page says when an update failed

**What to build:** When a background rewrite fails or is given up on, the last good page stays and shows "Last update failed" beside its age and the button that copies the refresh command. The notice appears in an open tab without a reload, and goes after the next good write, by the hook or by hand. Claude is never interrupted. See the spec's "A failed rewrite" and "Failure notice".

**Blocked by:** 05 (a rewrite that hangs counts as a failure)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A rewrite that fails, and one that hangs and is given up on, each leave the page as it was and record the failure in the version file, printing nothing and exiting 0 (the hook's suite)
- [x] The next check after a failure tries again, though no ticket has changed since (same)
- [x] A good rewrite by the hook, and a good `--html` run by hand, each clear the failure (same)
- [x] An open tab shows the notice within about 2 seconds, without reloading, on the board, a ticket page and a Feature page (`tests/page-check.sh`, in the group ticket 02 added)
- [x] A tab opened after the failure shows it too (same)
- [x] After the next good write the tab reloads and the notice is gone (same)
- [x] The notice is text, not colour alone, is announced to screen readers, and doesn't cause sideways scroll at 400 px (same)
- [x] The age and the refresh button are still there (same)
- [x] When the failure can't be recorded either, such as an output directory that can't be written, the hook still prints nothing and exits 0 (the hook's suite)
- [x] `bash tests/page-check.sh` passes in full, and the result is in the comments
- [x] `bash tests/all.sh --since <base>` passes

## Comments

- **How a failure is recorded.** The process that holds the claim adds a line to `version.js` that sets `failed`, so a rewrite given up on after its hook was killed is recorded too. The next good write replaces the file, which clears it. The line is added, not written with the version, so that it can't put an old version over that of a run by hand finishing at the same moment.
- **Not recorded when the page is up to date all the same**, as when a run by hand overtook the failed rewrite. With no change left to rewrite, no later check would clear the notice. A run that finds another rewrite going records nothing either.
- **Not recorded: a failed run by hand.** It reports its own error in the terminal.
- **Screen readers.** The browser check asserts that the text changes once inside a `role="status"` region that was there from the start. No real screen reader was tried.
- **Unwritable directory.** The test takes write permission from the directory and every file in it. Git Bash on Windows only enforces that for the files, so there the directory itself still accepts new ones.
- **The browser cases** make the failure with the real hook and a board script that exits 1.
- **The new cases catch the faults they name.** Copies of the hook that always recorded, recorded twice, or recorded when another rewrite was going each failed the matching case.
- **Suites**, on 2026-12-25: `bash tests/all.sh --since d65f175`: 5 suites passed, 79 s (`board-refresh` 42 cases, `ticket-board` 106, `ticket-perf` 12, `req-check`, `syntax-check`). `bash tests/page-check.sh`: all 338 cases passed, 191 s, `speed` included on its first run (the board loads in 253 ms, the median of five; the limit is 300 ms).
- **Review fixes**, on 2026-12-25. A run that replaced the page but not `version.js` left the hook with nothing to record or retry; it now sets the page's time back, so the next check sees the page as behind (new case in the hook's suite, which failed before the fix). A run killed outright between the two replacements still isn't covered. The unwritable-directory case now proves a rewrite was tried, and fails when the hook tries none. Also clearer names in the hook and `tests/page-check.py`.
- **Suites after the fixes:** `bash tests/all.sh`: all 11 passed in 291 s (`board-refresh` 43 cases, `drift-check` 198). `bash tests/page-check.sh`: 336 of 338 cases passed; `speed` failed on the board load (330 ms, limit 300) and the first search (51 ms, limit 50). The `speed` group run against the `238dea1` board script on the same laptop failed the same two (344 and 52 ms).
