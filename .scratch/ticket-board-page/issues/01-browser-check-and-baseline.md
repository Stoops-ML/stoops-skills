# 01: Browser check for the page, and a speed baseline

**What to build:** One command that builds a scratch repo, writes the Ticket board page with the board script, and drives it in Chrome through `uv`, as in the spec's second seam. It starts by covering the page as it is today, so the later tickets extend it rather than invent it. It can also build a repo of 500 tickets and time the page on it. Before anything changes, record how long writing the page takes now and where that time goes. No change to the page or the board script.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] One command, documented in the workflow doc, runs the check and exits non-zero naming each failed case; a filter runs one group of cases
- [ ] It covers today's page: the open tickets are listed, the feature filter narrows them, the title search works, there are no script errors and no network requests, and nothing scrolls sideways at 400 px
- [ ] The network check fails when a page does request something, and the script-error check fails when a page does throw: each shown once with a deliberately broken copy of the page (manual, recorded in the notes)
- [ ] With Chrome or `uv` missing it stops with a message naming what is missing, and never reports a pass (shown for each by hiding it from the check)
- [ ] It opens no visible window and leaves no scratch files behind, including after a failed run
- [ ] It is not run by `bash tests/all.sh` or by the commit hook, and changing it doesn't make `bash tests/all.sh --since <base>` select every suite
- [ ] It builds a repo of 500 tickets across at least 20 Features, with Specs, maps, blockers and mixed statuses, and prints the page's load time and its time to apply a filter there
- [ ] The notes record, on the Windows laptop: the median of at least five timed `--html` runs in this repo, a breakdown of where that time goes, and the 500-ticket times for today's page
- [ ] `bash tests/all.sh --since <base>` passes

## Notes

- The prototype in the spec's folder was driven the same way with Playwright and the installed Chrome. Its script was throwaway and isn't in the repo.
