# 08: Align the board when a title has non-ASCII characters

**What to build:** In the terminal board, a ticket whose title holds a multi-byte character has its markers out of line with the rest of its feature. Seen in this repo: `bash skills/ticket-board/board.sh --all` prints `stoops-skills-plugin` ticket 08 (`Conventions trial: `/to-spec` → `/to-tickets` → `/implement` → `/code-review``, three `→`) with `[resolved]` four columns left of the other rows. `board.sh` measures the title column with `${#title}` (line 113) and pads with `printf '%-*s'` (line 119). Bash's `printf` pads by bytes, and `${#…}` depends on the locale, so a 3-byte `→` takes one column but counts as more. Pad each title to the width in characters, so every row's markers start in the same column whatever the title holds. The page is unaffected: its data carries the titles, not padded text.

Found when trying ticket 05's page (2026-12-04).

**Blocked by:** none

**Status:** ready-for-agent

- [ ] Within one feature, the markers of a title with non-ASCII characters (`→`, `é`, an em dash) start in the same column as those of an ASCII title, whichever of them is longest. Checked by a new case in `tests/ticket-board.test.sh` that compares the character offset of `[` on each row.
- [ ] The same holds under `LC_ALL=C` and under a UTF-8 locale, so the result doesn't depend on the user's locale (the same case, run under both)
- [ ] An all-ASCII board prints exactly as before (the existing cases pass unedited)
- [ ] `bash tests/ticket-board.test.sh` passes
