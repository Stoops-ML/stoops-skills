# 08: Speed at 500 tickets, docs and release

**What to build:** The finished page is held to the spec's speed limits, with anything over them fixed. The README and the workflow doc describe the board as it now is, and the plugin version goes up.

**Blocked by:** 02, 07

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] On the 500-ticket repo, the board loads within 300 ms, and applying a filter, searching and opening a ticket each take under 50 ms, counting the first search, which parses the texts (the browser check, which fails over a limit; the notes give the median of at least five runs)
- [ ] Writing the page in this repo with `--no-open` takes no longer than the baseline in ticket 01's notes: the median of at least five runs, taken the same way (manual, both numbers in the notes)
- [ ] `bash tests/ticket-perf.test.sh` passes, with the `--html` bound at most one above what it was before this Spec
- [ ] The whole browser check passes, and every ticket and Feature page in this repo opens without a script error
- [ ] The page names no external resource and makes no network request (`tests/ticket-board.test.sh` and the browser check)
- [ ] The README's Ticket board section covers the page as it is, `--no-open`, what `--all` and a Feature name now do, and that the page holds the full text of every ticket and Spec; its sample terminal board still matches a real run (`bash tests/ticket-board.test.sh readme` for the sample, the rest manual)
- [ ] The `ticket-board` skill describes the arguments as they now work, and still only runs the script and relays its output
- [ ] The workflow doc says when to run the browser check, and its line on the ticket board suite is up to date
- [ ] The docs use **Feature** and **Ticket board** as `GLOSSARY.md` defines them
- [ ] The full suite, `bash tests/all.sh`, passes
- [ ] The plugin version gets a minor bump in its own commit

## Notes

- If a limit can't be met, leave its box open and record the number. Don't loosen the limit in the check.
- Ticket 05 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 05 is a check of its folder icon by hand.
- Ticket 06 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 06 is a look at its focus rings by hand.
