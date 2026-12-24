# 03: Workbench board with every ticket and checkbox filters

**What to build:** The page becomes the Workbench board: a sidebar of Features with their open counts and progress, and dense one-line tickets grouped by Feature, each group with a slim status bar. The page always holds every ticket and opens with closed ones hidden. Feature, status, type and blocked are dropdowns of checkboxes with a Deselect all button at the top. Filters and sort live in the page's address. See the spec's filter, address and data decisions, and design A in the prototype for the look. The prototype shows what to aim for; its code isn't to be promoted.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The page's data holds every ticket and Feature with and without `--all`, and with a Feature argument; the terminal output is unchanged in all of those cases (`tests/ticket-board.test.sh`; the cases asserting the old rules change, and the notes list them)
- [ ] The page opens with everything ticked except `resolved` and `wontfix` (the browser check)
- [ ] Each dropdown has Deselect all at the top, which becomes Select all when nothing is ticked; nothing ticked shows no tickets; the dropdown stays open while boxes are ticked, and closes on Escape or a click elsewhere (same)
- [ ] Each closed dropdown says how much is ticked, and Reset restores the starting state (same)
- [ ] With only free or only blocked ticked, closed tickets don't show; with both ticked they follow the status filter (same)
- [ ] Sorting by number, title and status works within each group, and groups collapse (same)
- [ ] Filters and sort survive a reload and Back, and an address with an unknown filter value still shows a board (same)
- [ ] Headline counts, the sidebar and the status bars don't change with the filters; each bar gives its exact counts on hover and to a screen reader (same)
- [ ] With no Open tickets the page says everything is closed, shows a tile per finished Feature, and its button shows the closed tickets (same)
- [ ] A Feature with a Spec or a map and no tickets is in the sidebar, and a repo with no tickets at all shows a plain message (same)
- [ ] Every status is written as text beside its colour; the page follows the system's light or dark setting, and the toggle overrides it and is remembered (same)
- [ ] No sideways scroll at 400 px, no script errors, no network requests (same)
- [ ] The old chart section is gone
- [ ] It looks right in light and dark at desktop and narrow widths (manual)
- [ ] `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket; `bash tests/all.sh --since <base>` passes

## Notes

- Until ticket 05, a Feature argument with `--html` writes the whole board and starts on the board.
- Ticket 01 found that today's ticket table scrolls sideways inside its card at 400 px (669 px in 334), which the browser check's `narrow` group doesn't see, as it measures only the page. When replacing the table, make that group also fail on any part of the board that scrolls sideways.
