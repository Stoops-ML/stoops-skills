# 04: Ticket pages

**What to build:** Every ticket opens as its own page inside the file, with its own address. It shows the title, status, type, full file path with an icon to copy it and an icon to open it in VS Code, links to the tickets it is blocked by and blocks, links to the previous and next ticket, and the ticket's text formatted. Back returns to the board where it was left. See the spec's decisions on data, addresses, paths, copying and the markdown shown.

**Blocked by:** 03

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The page's data holds each ticket's path, all its blockers as written, and its text, plus the repo root (`tests/ticket-board.test.sh`)
- [x] Text round-trips exactly with quotes, backslashes, tabs, non-ASCII characters, CRLF line endings and a literal closing script tag (same)
- [x] Inputs today's tests don't cover: an empty ticket file, a file with no final newline, and two tickets with one number, where each is reachable at its own address (same, and the browser check)
- [x] Every text is read inside the one process that encodes the data: `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket
- [x] The texts are kept apart from the board's data, and aren't parsed until a ticket is opened (the browser check)
- [x] A row opens its ticket; the address can be reloaded and opened in a new tab; an address for a ticket that doesn't exist shows the board (same)
- [x] Back restores the filters, sort and scroll position (same)
- [x] The path is absolute and in the system's native form; the VS Code link is right for a path containing a space (same)
- [x] The copy button puts exactly the path shown on the clipboard and says so, also when the clipboard API is refused (same)
- [x] The blocked by, blocks, previous and next links go to the right tickets; a blocker that doesn't exist is shown as missing, not as a link (same)
- [x] The markdown listed in the spec is formatted, with criteria as ticked and unticked boxes, and the header fields aren't repeated in the body (same)
- [x] HTML, script, and `javascript:` links in a ticket are shown as text and never run (same)
- [x] Every ticket in this repo opens without a script error (same, pointed at this repo)
- [x] Both icons work against a real ticket on Windows: the pasted path is right and VS Code opens the file (manual)
- [x] `bash tests/all.sh --since <base>` passes

## Notes

- **Results (2026-12-24).** `bash tests/page-check.sh`: all passed. `bash tests/all.sh`: every suite passed but `ticket-board.test.sh`, whose "names no external resource" case took two strings in the page's script for web addresses; fixed, and `bash tests/all.sh --since 35f269c` then passed. `ticket-perf.test.sh` passed with its bounds unchanged; `drift-check.test.sh` 198 passed.
- **500 tickets.** Times varied a lot on a busy laptop. Loads ran from 231 to 429 ms (median), ticket opening from 32 to 65 ms. Run back to back, this page and the base's took 321 and 190 ms to load in one pair, 238 and 286 ms in the next. Ticket 08 owns the 300 ms and 50 ms limits; measure them on a quiet machine.
- A relative link to another file in the repo opens in VS Code, a ticket or Spec included. Ticket 05 makes those open their page here.
- **After review.** A `Blocked by:` line that says more than numbers now stays in the text; emphasis around a code span with `*` renders; an image stays as text. After the fixes, `bash tests/page-check.sh` and `bash tests/all.sh --since 35f269c` passed.
- `saved-user-stories/01` shows as blocking itself: the shared ticket library reads the `01` in "conform-new-repos ticket 01" as this Feature's. Unchanged here, since blockers come only from that library.
- **Looks.** Checked by Claude from headless Chrome screenshots of this ticket's page: light and dark at 1280 px, light at 400 px.

## To check by hand

1. Run `/ticket-board --html` (or `bash skills/ticket-board/board.sh --html`) in this repo and click this ticket.
2. Press the copy icon beside the path, then paste into a terminal or an editor: it should be this file's full path, with backslashes.
3. Press the `< >` icon and allow the browser to open VS Code: VS Code should open this file.

If both work, tick the last-but-one box and set `Status: resolved`.

**Checked by hand (2026-12-24).** The user reported that both icons work on a real ticket.
