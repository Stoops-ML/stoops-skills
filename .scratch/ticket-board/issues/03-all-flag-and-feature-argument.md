# 03: `--all` and the feature argument

**What to build:** `--all` adds resolved and wontfix tickets to the terminal board. A feature name as an argument limits the board to that feature, and an unknown name prints a clear message with the list of known features. Features charted with a wayfinding map are included, and a feature with a Spec but no tickets is listed with a note saying so.

Spec: `.scratch/ticket-board/spec.md` (user stories 3, 12, 18, 19).

**Blocked by:** 02 (Terminal board, default view)

**Status:** ready-for-agent

- [ ] With `--all`, resolved and wontfix tickets appear, and the summary still counts open and closed correctly
- [ ] A feature argument shows only that feature; an unknown feature prints a message listing the known ones
- [ ] A feature with a `map.md` is included, and a feature with a `spec.md` and no tickets appears with a note
- [ ] Each of the above is a case in `tests/ticket-board.test.sh`
