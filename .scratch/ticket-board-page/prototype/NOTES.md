# Prototype verdict

Question: what should the expanded Ticket board page look like? Three designs, switchable with `?variant=A|B|C`. Build with `uv run .scratch/ticket-board-page/prototype/build.py`, then open `.scratch/.status/prototype.html`.

**Answer (2026-12-24):** A (Workbench) is the layout, with two parts taken from the others:

- B's section outline beside specs
- C's finished-feature tiles when everything is closed

Settled alongside it:

- Writing the page is no slower than before the change (about 1.9 s in this repo), with no process started per ticket or feature.
- With 500 tickets, the board loads within 300 ms, and filtering or opening a ticket takes under 50 ms. The prototype was measured only at 74 tickets.
- No libraries, web fonts or network requests.
- "No status" is flagged as a problem only in features without a map.
- "Up next" copies the command `/whats-next` would give: `/wayfinder <map>` for a map's tickets, `/implement <ticket>` otherwise.

The parsing in `build.py` is a rough copy of `lib/tickets.sh`; the real page gets its data from `board.sh`. The copy and VS Code icons were not clicked in a test.
