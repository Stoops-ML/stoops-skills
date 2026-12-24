# 08: Speed at 500 tickets, docs and release

**What to build:** The finished page is held to the spec's speed limits, with anything over them fixed. The README and the workflow doc describe the board as it now is, and the plugin version goes up.

**Blocked by:** 02, 07

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] On the 500-ticket repo, the board loads within 300 ms, and applying a filter, searching and opening a ticket each take under 50 ms, counting the first search, which parses the texts (the browser check, which fails over a limit; the notes give the median of at least five runs)
- [x] Writing the page in this repo with `--no-open` takes no longer than the baseline in ticket 01's notes: the median of at least five runs, taken the same way (manual, both numbers in the notes)
- [x] `bash tests/ticket-perf.test.sh` passes, with the `--html` bound at most one above what it was before this Spec
- [x] The whole browser check passes, and every ticket and Feature page in this repo opens without a script error
- [x] The page names no external resource and makes no network request (`tests/ticket-board.test.sh` and the browser check)
- [x] The README's Ticket board section covers the page as it is, `--no-open`, what `--all` and a Feature name now do, and that the page holds the full text of every ticket and Spec; its sample terminal board still matches a real run (`bash tests/ticket-board.test.sh readme` for the sample, the rest manual)
- [x] The `ticket-board` skill describes the arguments as they now work, and still only runs the script and relays its output
- [x] The workflow doc says when to run the browser check, and its line on the ticket board suite is up to date
- [x] The docs use **Feature** and **Ticket board** as `GLOSSARY.md` defines them
- [x] The full suite, `bash tests/all.sh`, passes
- [x] The plugin version gets a minor bump in its own commit

## Notes

- If a limit can't be met, leave its box open and record the number. Don't loosen the limit in the check.
- Ticket 05 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 05 is a check of its folder icon by hand.
- Ticket 06 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 06 is a look at its focus rings by hand.
- **Speed at 500 tickets (2026-12-24).** `bash tests/page-check.sh` passed whole. Medians of five runs there: loaded in 256 ms (slowest 288 ms); filter applied in 25 ms; first search in 30 ms; ticket opened in 21 ms. The check now fails on a median over a limit: a copy of the page stalled by 400 ms at load and 80 ms on each event failed all four.
- **Load has little room.** Three runs of `speed` gave load medians of 298, 256 and 254 ms. One full check, while the laptop was busy (121 s instead of about 50), failed on load (452 ms) and first search (64 ms). No limit was loosened and the page's script is unchanged.
- **Time to write the page** (manual). Nine runs each, alternating, in this repo (71 tickets): median **1.96 s** with `--no-open`, against **2.16 s** for the pre-Spec script (`4c2daf4`) on the same machine and ticket 01's baseline of **2.0 s**. Before the fix it was 2.48 s. The cost was bash copying `page.html` line by line (about 300 ms); the `perl` process that encodes the data now writes the page and formats its time, so `--html` starts one process fewer. The page is the same byte for byte apart from its times.
- **Suites.** `bash tests/all.sh`: all 10 passed in 372 s, over the 300 s budget; `drift-check.test.sh` 198 passed. `ticket-perf.test.sh` passed with `HTML_BOUND` still 5, its value before this Spec. `ticket-board.test.sh`, `readme` section included, passed (100 cases).
- **README** prose checked by Claude against the page's source and the browser check's cases (manual).
- **After review.** The check now also times a first ticket opened before any search, the one that parses the texts: median 26 ms over five runs (ticket opened again: 11 ms). `bash tests/page-check.sh` then passed whole (loaded in 277 ms, slowest 284 ms; filter 25 ms; first search 30 ms), and `bash tests/all.sh --since 68c34c2` passed. The README now says a missing status isn't flagged in a Feature with a map.
- **A flaky case.** One whole run failed "feature: with neither a Spec nor a map the page shows what there is"; it passed in four runs of its group and in the next whole run. It reads the page straight after changing the address, which is the likely cause (not confirmed). The case predates this ticket.
