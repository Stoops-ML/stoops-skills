# 08: Align the board when a title has non-ASCII characters

**What to build:** In the terminal board, a ticket whose title holds a multi-byte character has its markers out of line with the rest of its feature. Seen in this repo: `bash skills/ticket-board/board.sh --all` prints `stoops-skills-plugin` ticket 08 (`Conventions trial: `/to-spec` → `/to-tickets` → `/implement` → `/code-review``, three `→`) with `[resolved]` four columns left of the other rows. `board.sh` measures the title column with `${#title}` (line 113) and pads with `printf '%-*s'` (line 119). Bash's `printf` pads by bytes, and `${#…}` depends on the locale, so a 3-byte `→` takes one column but counts as more. Pad each title to the width in characters, so every row's markers start in the same column whatever the title holds. The page is unaffected: its data carries the titles, not padded text.

Found when trying ticket 05's page (2026-12-04).

**Blocked by:** none

**Status:** resolved

- [x] Within one feature, the markers of a title with non-ASCII characters (`→`, `é`, an em dash) start in the same column as those of an ASCII title, whichever of them is longest. Checked by a new case in `tests/ticket-board.test.sh` that compares the character offset of `[` on each row.
- [x] The same holds under `LC_ALL=C` and under a UTF-8 locale, so the result doesn't depend on the user's locale (the same case, run under both)
- [x] An all-ASCII board prints exactly as before (the existing cases pass unedited)
- [x] `bash tests/ticket-board.test.sh` passes

## Notes

- `board.sh` counts a title's length as its bytes less the UTF-8 continuation bytes (`0x80`-`0xBF`), with a bash pattern substitution (no process per ticket), and pads each title by hand with `printf '%s%*s'`. The script still runs under `LC_ALL=C`, so the count doesn't depend on the caller's locale. Characters that take two terminal columns (CJK, most emoji) still count as one; the ticket asks for the width in characters.
- New section `align` in `tests/ticket-board.test.sh`: two features, one where an ASCII title is longest and one where a title with `→` and `é` is longest. It reads the raw output as UTF-8 (`perl -CS`) and checks every ticket row of a feature has its first `[` at the same character offset, under `LC_ALL=C` and `LC_ALL=C.UTF-8`. Both cases failed before the change (offsets 41, 44, 47 in one feature) and pass after.
- In this repo, `bash skills/ticket-board/board.sh --all stoops-skills-plugin` now prints ticket 08's `[resolved]` in line with 07 and 09.
- Full suite (`bash tests/all.sh`): every suite passed; `drift-check.test.sh` 168 passed, `ticket-board.test.sh` 68 cases in 345 s, existing cases unedited.
- Review (`/code-review 9dff517`, Standards and Spec sub-agents): no hard violations, nothing missing. In the follow-up commit, the stripped title gets its own variable (`stripped`) instead of reusing `len` for two values. Left as is: the parallel `lens` array, which matches the existing `nums`/`titles`/`attrs` pattern, and the `C.UTF-8` run of the test. Because `board.sh` pins `LC_ALL=C`, that run takes the same path as the `C` run, but the ticket asks for it, and it guards against that line being removed.
