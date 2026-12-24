# 04: Ticket pages

**What to build:** Every ticket opens as its own page inside the file, with its own address. It shows the title, status, type, full file path with an icon to copy it and an icon to open it in VS Code, links to the tickets it is blocked by and blocks, links to the previous and next ticket, and the ticket's text formatted. Back returns to the board where it was left. See the spec's decisions on data, addresses, paths, copying and the markdown shown.

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The page's data holds each ticket's path, all its blockers as written, and its text, plus the repo root (`tests/ticket-board.test.sh`)
- [ ] Text round-trips exactly with quotes, backslashes, tabs, non-ASCII characters, CRLF line endings and a literal closing script tag (same)
- [ ] Inputs today's tests don't cover: an empty ticket file, a file with no final newline, and two tickets with one number, where each is reachable at its own address (same, and the browser check)
- [ ] Every text is read inside the one process that encodes the data: `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket
- [ ] The texts are kept apart from the board's data, and aren't parsed until a ticket is opened (the browser check)
- [ ] A row opens its ticket; the address can be reloaded and opened in a new tab; an address for a ticket that doesn't exist shows the board (same)
- [ ] Back restores the filters, sort and scroll position (same)
- [ ] The path is absolute and in the system's native form; the VS Code link is right for a path containing a space (same)
- [ ] The copy button puts exactly the path shown on the clipboard and says so, also when the clipboard API is refused (same)
- [ ] The blocked by, blocks, previous and next links go to the right tickets; a blocker that doesn't exist is shown as missing, not as a link (same)
- [ ] The markdown listed in the spec is formatted, with criteria as ticked and unticked boxes, and the header fields aren't repeated in the body (same)
- [ ] HTML, script, and `javascript:` links in a ticket are shown as text and never run (same)
- [ ] Every ticket in this repo opens without a script error (same, pointed at this repo)
- [ ] Both icons work against a real ticket on Windows: the pasted path is right and VS Code opens the file (manual)
- [ ] `bash tests/all.sh --since <base>` passes
