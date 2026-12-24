# 07: Up next, criteria progress and problem flags

**What to build:** An Up next strip at the top of the board shows each Feature's frontier ticket with the command that starts it, ready to copy, matching `/whats-next`. Each ticket shows how many of its criteria are ticked, and tickets that look wrong are flagged. The page says how old it is and copies the command that refreshes it. See the spec's decisions on the Up next command, problem flags and criteria progress.

**Blocked by:** none

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The command is `/wayfinder <map>` for a Feature with a map and no Spec, and `/implement <ticket>` with a Spec, with both, and with neither; its ticket or map is the one the facts script behind `/whats-next` prints for the same repo (`tests/ticket-board.test.sh`)
- [x] The strip shows every Feature's frontier ticket whatever the filters say, shows the command before it is copied, copies exactly that, and is absent when there is no frontier ticket (the browser check)
- [x] The frontier ticket's own page has the same command (same)
- [x] Progress counts ticked and all checkbox lines, on rows and on the ticket's page; a ticket with none shows no progress (same)
- [x] Inputs that could miscount: indented checkboxes, `[X]`, CRLF endings, and a checkbox line inside a fenced code block, which isn't counted (same)
- [x] Sorting by criteria progress works, with tickets that have none last (same)
- [x] Flagged on rows and on the ticket's page, each with its reason in words: an unrecognised status, a missing status, a blocker with no such ticket, and `resolved` with an unticked criterion (same)
- [x] Not flagged: a missing status in a Feature with a map, `wontfix` with unticked criteria, and a blocker written with or without its leading zero (same)
- [x] The page gives its age in words, computed when it is viewed, and its button copies `/ticket-board --html` (same)
- [x] `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket; `bash tests/all.sh --since <base>` passes

## Notes

- In this repo, two resolved tickets have unticked criteria today: ticket 04 of `spec-driven-workflow` and ticket 11 of `stoops-skills-plugin`. They should be flagged; don't edit them.
- This ticket and 06 both change the page. Don't work them at the same time.
- Ticket 04 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 04 is a check of its two icons by hand.
- **Results (2026-12-24).** `bash tests/page-check.sh`: all passed. `bash tests/all.sh`, the full run: all passed in 472 s, over the 300 s budget; `drift-check.test.sh` 198 passed.
- **The first note above is wrong about ticket 04** of `spec-driven-workflow`: its only `- [ ]` lines are examples inside a fenced code block, so it has no criteria and is not flagged. Ticket 11 of `stoops-skills-plugin` is flagged.
- **Speed, for 08.** At 500 tickets the board now loads in about 30 to 70 ms more than at `808e632`, in paired runs on one machine (312 and 278 ms before, 389 and 350 ms after; an earlier full run gave 304 ms). That can put it over the 300 ms limit. The Up next strip (25 entries there) is the largest single part, about 20 to 40 ms. Filtering, searching and opening stayed at or about 50 ms or under (slowest first search 51 ms). The browser check after the review fixes loaded in 255 ms (slowest 259 ms), so single runs vary widely; 08's median of at least five runs should settle it.
- **Choices the criteria left open.** Progress sorts least done first. `open` and any other status outside the glossary's seven is flagged. A checkbox inside a quote isn't counted. The age is in the sidebar's footer, which on a narrow window is reached by scrolling the sidebar.
- **After review.** A line starting with a three-backtick code span, or a fence opened on a list item's line, made the count drop or miscount later criteria; both are fixed and tested. The full run includes `tests/ticket-perf.test.sh`, which passed with the bounds unchanged.
