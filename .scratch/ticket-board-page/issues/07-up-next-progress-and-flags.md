# 07: Up next, criteria progress and problem flags

**What to build:** An Up next strip at the top of the board shows each Feature's frontier ticket with the command that starts it, ready to copy, matching `/whats-next`. Each ticket shows how many of its criteria are ticked, and tickets that look wrong are flagged. The page says how old it is and copies the command that refreshes it. See the spec's decisions on the Up next command, problem flags and criteria progress.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The command is `/wayfinder <map>` for a Feature with a map and no Spec, and `/implement <ticket>` with a Spec, with both, and with neither; its ticket or map is the one the facts script behind `/whats-next` prints for the same repo (`tests/ticket-board.test.sh`)
- [ ] The strip shows every Feature's frontier ticket whatever the filters say, shows the command before it is copied, copies exactly that, and is absent when there is no frontier ticket (the browser check)
- [ ] The frontier ticket's own page has the same command (same)
- [ ] Progress counts ticked and all checkbox lines, on rows and on the ticket's page; a ticket with none shows no progress (same)
- [ ] Inputs that could miscount: indented checkboxes, `[X]`, CRLF endings, and a checkbox line inside a fenced code block, which isn't counted (same)
- [ ] Sorting by criteria progress works, with tickets that have none last (same)
- [ ] Flagged on rows and on the ticket's page, each with its reason in words: an unrecognised status, a missing status, a blocker with no such ticket, and `resolved` with an unticked criterion (same)
- [ ] Not flagged: a missing status in a Feature with a map, `wontfix` with unticked criteria, and a blocker written with or without its leading zero (same)
- [ ] The page gives its age in words, computed when it is viewed, and its button copies `/ticket-board --html` (same)
- [ ] `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket; `bash tests/all.sh --since <base>` passes

## Notes

- In this repo, two resolved tickets have unticked criteria today: ticket 04 of `spec-driven-workflow` and ticket 11 of `stoops-skills-plugin`. They should be flagged; don't edit them.
- This ticket and 06 both change the page. Don't work them at the same time.
- Ticket 04 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 04 is a check of its two icons by hand.
