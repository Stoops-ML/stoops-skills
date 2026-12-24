# 01: Browser check for the page, and a speed baseline

**What to build:** One command that builds a scratch repo, writes the Ticket board page with the board script, and drives it in Chrome through `uv`, as in the spec's second seam. It starts by covering the page as it is today, so the later tickets extend it rather than invent it. It can also build a repo of 500 tickets and time the page on it. Before anything changes, record how long writing the page takes now and where that time goes. No change to the page or the board script.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] One command, documented in the workflow doc, runs the check and exits non-zero naming each failed case; a filter runs one group of cases
- [x] It covers today's page: the open tickets are listed, the feature filter narrows them, the title search works, there are no script errors and no network requests, and nothing scrolls sideways at 400 px
- [x] The network check fails when a page does request something, and the script-error check fails when a page does throw: each shown once with a deliberately broken copy of the page (manual, recorded in the notes)
- [x] With Chrome or `uv` missing it stops with a message naming what is missing, and never reports a pass (shown for each by hiding it from the check)
- [x] It opens no visible window and leaves no scratch files behind, including after a failed run
- [x] It is not run by `bash tests/all.sh` or by the commit hook, and changing it doesn't make `bash tests/all.sh --since <base>` select every suite
- [x] It builds a repo of 500 tickets across at least 20 Features, with Specs, maps, blockers and mixed statuses, and prints the page's load time and its time to apply a filter there
- [x] The notes record, on the Windows laptop: the median of at least five timed `--html` runs in this repo, a breakdown of where that time goes, and the 500-ticket times for today's page
- [x] `bash tests/all.sh --since <base>` passes

## Notes

- The prototype in the spec's folder was driven the same way with Playwright and the installed Chrome. Its script was throwaway and isn't in the repo.

### Implementation notes (2026-12-24)

- The command is `bash tests/page-check.sh [group ...]`: a wrapper that names a missing `uv`, around `tests/page-check.py`. `tests/all.sh` now ignores `tests/page-check.*`; `tests/runner.test.sh` covers that (red first).
- **Sideways scroll:** the check measures the page. At 400 px the page doesn't scroll sideways, but today's ticket table scrolls inside its card (669 px in 334). This ticket couldn't change the page, so the ticket that replaces the table has to fix it and can then make the check stricter.
- **Manual, broken copies** (`PAGE_CHECK_BOARD`, `clean` group): a copy that fetches `https://example.invalid/x` failed "no network requests" (and "no script errors", for the failed load); a copy that throws failed "no script errors" only. Both exit 1.
- **Manual, missing tools:** with `uv` off `PATH`, "uv is missing (not on PATH), so nothing was checked", exit 2. With `PAGE_CHECK_CHROME` naming no file, "Google Chrome is missing or won't start", exit 2.
- **Manual, leftovers:** the check's one `page-check-*` temp directory holds the scratch repos and Chrome's profile (seen during a run), and was gone after a passing run, a failed run and a missing Chrome. No window opened: Chrome runs headless.

### Baseline (Windows laptop, before any change to the page or the board script)

This repo: 71 tickets, 13 Feature folders, about 436 KB of tickets and Specs.

`board.sh --html`, nine runs: **median 2.0 s** (1.9 to 2.8 s). Without `--html`: median 1.8 s.

Where it goes, from nine runs of a throwaway copy with `$EPOCHREALTIME` marks (medians):

| Part | ms |
| --- | --- |
| bash start and sourcing | 45 |
| **reading and parsing the tickets** | **1495** |
| counting open and closed | 56 |
| frontier, terminal lines and page records | 148 |
| `mkdir` and the page's `.gitignore` | 60 |
| `date` | 61 |
| encoding the data (`perl`) | 213 |
| writing the page | 88 |
| the final `cd && pwd` | 35 |

The parts are medians from a separate set of runs, of the marked copy, whose median total was 2.3 s (2.0 to 2.9 s), so compare them as shares of a run, and compare later totals with the 2.0 s above.

The loading time is bash reading bytes, not opening files: opening the 71 ticket files takes 20 ms, `mapfile` of their 285 KB takes about 1.1 s whether as 71 files or one, and `perl` reads all 71 in about 80 ms. So the cost grows with the text in the tickets.

Today's page on 500 tickets (25 Features, about 4 KB a ticket), over three runs of the check: **loads in 210 to 255 ms** (medians of five; slowest load 290 ms) and **applies a status filter in 30 to 45 ms** (slowest 52 ms). Writing that page with `--all --html` takes **16 to 18 s** (2.5 s when the tickets are about 100 bytes each). The page is 104 KB, as it holds no ticket text yet.

`bash tests/all.sh --since 3f31839` ran every suite (the runner changed): all 10 pass, `drift-check.test.sh` 198 passed, 0 failed. It took 382 s, over the 300 s budget.
