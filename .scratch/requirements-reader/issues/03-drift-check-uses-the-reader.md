# 03: The drift check reads Areas and requirements through the reader

**What to build:** The drift check parses no requirements file format itself: the "shall" check, Area ownership and the `restored` lookup all go through the requirements reader. A `restored` ID must head an active requirement in the area file that the Area table of the same tree gives for its code, and its number may have any number of digits. See the spec (`../spec.md`).

**Blocked by:** 01, 02

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The separate Area table program and the drift check's own heading search are gone
- [x] A `restored` ID whose heading is in an area file other than the one the Area table gives for its code is denied
- [x] When no tree holds the ID and an area file couldn't be parsed, the deny message gives the parse error; finishing a merge, the other parent is still tried first
- [x] A `restored` trailer can't name a requirement or Area that the same commit adds
- [x] A `restored` ID with a number that isn't three digits is accepted
- [x] A missing, unreadable or cut-short reader blocks the commit, as the other program files do
- [x] Every other commit is allowed or denied as before, with the same messages; the only new or changed expectations in the suite are for the behaviour changes above
- [x] A commit without a `restored` trailer starts no more processes than before
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Before the change, `bash tests/drift-check.test.sh restored "program files"` failed 12 cases: the other-file, parse-error, digit-width and missing-reader ones.
- `bash tests/all.sh --since 181b786` passed, 8 of 10 suites (`board-refresh` and `runner` not selected): `drift-check.test.sh` 567 passed, 0 failed, 0 skipped. It took 734 s, over the budget.
- Suite changes besides the new cases: the `restored` fixture and the `merge: restored may name a requirement only the other branch had` case gained an Area table row for `aut`, which a `restored` trailer now needs; the program-file cases name `req-reader.pl` in place of `area-table.pl`.
- Uncovered input, compared by hand with the hook at 3fbdae0: an Area table with a `\|` in a cell, rows cut short (`| bil | two cells |`, `| crm |`, `|||`) and a file cell of `../..`. Source in two Areas with no trailer, and `restored` trailers naming the good row, the cut-short row and the `../..` row, each gave the same exit code and output before and after.
- No process count was measured: by reading the diff, the only change on a path without a `restored` trailer is that the one Area table `perl` now runs the reader's program.

## After review

- The parse-error deny now names the tree it read (`HEAD`, the merged commit or the staged files), and its advice fits that tree: a staged file is fixed and `git add`ed into the commit; during a merge, a broken `HEAD` or merged commit needs `git merge --abort` first.
- A table row naming anything but an area file (README.md, a subdirectory, a `../` path, a non-`.md` file) holds no `restored` ID, as before this ticket. The trace check still reads a tracked file such a row names (README.md, a subdirectory, a non-`.md` file), so a citation of an ID there passes it while the `restored` trailer is denied. That difference was left as is.
