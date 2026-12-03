# 03: `--all` and the feature argument

**What to build:** `--all` adds resolved and wontfix tickets to the terminal board. A feature name as an argument limits the board to that feature, and an unknown name prints a clear message with the list of known features. Features charted with a wayfinding map are included, and a feature with a Spec but no tickets is listed with a note saying so.

Spec: `.scratch/ticket-board/spec.md` (user stories 3, 12, 18, 19).

**Blocked by:** 02 (Terminal board, default view)

**Status:** ready-for-agent

- [x] With `--all`, resolved and wontfix tickets appear, and the summary still counts open and closed correctly
- [x] A feature argument shows only that feature; an unknown feature prints a message listing the known ones
- [x] A feature with a `map.md` is included, and a feature with a `spec.md` and no tickets appears with a note
- [x] Each of the above is a case in `tests/ticket-board.test.sh`

## Notes

`board.sh [--all] [feature]`. `--all` lists resolved and wontfix tickets with their status, and a feature whose tickets are all closed lists them instead of `(no open tickets)`. The summary line counts the features shown: all of them, or the named one. An unknown feature name prints `No feature named '<name>' under .scratch/. Known features: a, b.` on stderr and exits 1; an unknown option or a second name prints the usage and exits 2.

A feature is any directory under `.scratch/` with tickets, a `spec.md` or a `map.md`. A map with tickets is listed like any other, and its frontier marker matches `facts.sh`'s `maps_frontier`. A feature with no tickets shows `(spec, no tickets yet)`, or `(map, no tickets yet)` when it has a map and no Spec. A repo with no tickets still starts with `No tickets under .scratch/.` (or `.scratch/<name>/.` for a named feature), followed by any features that have a Spec or map and no tickets. A truly empty repo prints that line alone. The skill gains `argument-hint: "[--all] [feature]"` and says when to pass each argument. It doesn't substitute `$ARGUMENTS`, so free text typed after the command never reaches the script.

Tests: `tests/ticket-board.test.sh` gains the `all`, `feature` and `kinds` sections and two `empty` cases, 48 cases in all, all pass. Full suite: `drift-check.test.sh` 168 passed, 0 failed; the facts (unedited), templates, hook-try and syntax-check tests pass.

Tried in this repo: `bash skills/ticket-board/board.sh ticket-board` printed `Tickets: 4 open, 2 closed` and 03–06; `board.sh nope` listed the six known features and exited 1. The prompt itself wasn't tried through the installed plugin, which is older than this branch.
