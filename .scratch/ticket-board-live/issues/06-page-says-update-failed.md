# 06: The page says when an update failed

**What to build:** When a background rewrite fails or is given up on, the last good page stays and shows "Last update failed" beside its age and the button that copies the refresh command. The notice appears in an open tab without a reload, and goes after the next good write, by the hook or by hand. Claude is never interrupted. See the spec's "A failed rewrite" and "Failure notice".

**Blocked by:** 05 (a rewrite that hangs counts as a failure)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A rewrite that fails, and one that hangs and is given up on, each leave the page as it was and record the failure in the version file, printing nothing and exiting 0 (the hook's suite)
- [ ] The next check after a failure tries again, though no ticket has changed since (same)
- [ ] A good rewrite by the hook, and a good `--html` run by hand, each clear the failure (same)
- [ ] An open tab shows the notice within about 2 seconds, without reloading, on the board, a ticket page and a Feature page (`tests/page-check.sh`, in the group ticket 02 added)
- [ ] A tab opened after the failure shows it too (same)
- [ ] After the next good write the tab reloads and the notice is gone (same)
- [ ] The notice is text, not colour alone, is announced to screen readers, and doesn't cause sideways scroll at 400 px (same)
- [ ] The age and the refresh button are still there (same)
- [ ] When the failure can't be recorded either, such as an output directory that can't be written, the hook still prints nothing and exits 0 (the hook's suite)
- [ ] `bash tests/page-check.sh` passes in full, and the result is in the comments
- [ ] `bash tests/all.sh --since <base>` passes
