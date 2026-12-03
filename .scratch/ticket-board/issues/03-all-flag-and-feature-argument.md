# 03: `--all` and the feature argument

**What to build:** `--all` adds resolved and wontfix tickets to the terminal board. A feature name as an argument limits the board to that feature, and an unknown name prints a clear message with the list of known features. Features charted with a wayfinding map are included, and a feature with a Spec but no tickets is listed with a note saying so.

Spec: `.scratch/ticket-board/spec.md` (user stories 3, 12, 18, 19).

**Blocked by:** 02 (Terminal board, default view)

**Status:** resolved

- [x] With `--all`, resolved and wontfix tickets appear, and the summary still counts open and closed correctly
- [x] A feature argument shows only that feature; an unknown feature prints a message listing the known ones
- [x] A feature with a `map.md` is included, and a feature with a `spec.md` and no tickets appears with a note
- [x] Each of the above is a case in `tests/ticket-board.test.sh`

## Notes

`board.sh [--all] [feature]`. `--all` lists resolved and wontfix tickets with their status, and a feature whose tickets are all closed lists them instead of `(no open tickets)`. The summary line counts the features shown: all of them, or the named one. An unknown feature name prints `No feature named '<name>' under .scratch/. Known features: a, b.` on stderr and exits 1; an unknown option or a second name prints the usage and exits 2.

A feature is any directory under `.scratch/` with tickets, a `spec.md` or a `map.md`. A map with tickets is listed like any other, and its frontier marker matches `facts.sh`'s `maps_frontier`. A feature with no tickets shows `(spec, no tickets yet)`, or `(map, no tickets yet)` when it has a map and no Spec. A repo with no tickets still starts with `No tickets under .scratch/.` (or `.scratch/<name>/.` for a named feature), followed by any features that have a Spec or map and no tickets. A truly empty repo prints that line alone. The skill gains `argument-hint: "[--all] [feature]"` and says when to pass each argument. It doesn't substitute `$ARGUMENTS`, so free text typed after the command never reaches the script.

Tests: `tests/ticket-board.test.sh` gains the `all`, `feature` and `kinds` sections and two `empty` cases, 48 cases in all, all pass. Full suite: `drift-check.test.sh` 168 passed, 0 failed; the facts (unedited), templates, hook-try and syntax-check tests pass.

Tried in this repo: `bash skills/ticket-board/board.sh ticket-board` printed `Tickets: 4 open, 2 closed` and 03–06; `board.sh nope` listed the six known features and exited 1. The prompt itself wasn't tried through the installed plugin, which is older than this branch.

Review (Standards and Spec, against a4b7056): no hard violations and no requirement missing. Fixed in the follow-up: with `--all`, a closed ticket no longer gets a blocked or free marker (a wontfix ticket printed `[blocked by 03]`); a trailing slash on the feature name is accepted, and an empty name is reported as unknown; `tickets_of` runs once per feature; `only` is now `name`; the skill's step 2 no longer restates "relay verbatim", and step 1 no longer calls any directory under `.scratch/` a feature. In the test, a new `exact` helper (everything printed, then the exit code) replaces four inline checks, and `new_repo` clears `args`. New cases cover the closed-ticket marker, the trailing slash, the empty name, and the two usage errors, one case each.

Not changed:
- With a feature named, the summary counts that feature only, where the spec says "overall". The criterion only asks that it count correctly, so this is a choice for the user to confirm.
- The feature rule (tickets, `spec.md` or `map.md`) is written in `board.sh`, and `facts.sh` has its own copy, which counts any `.md` in `issues/` as a ticket. For a feature whose `issues/` holds only unnumbered files, the board shows `(spec, no tickets yet)` and `facts.sh` leaves the feature out of `specs_without_tickets`. Moving the rule into `lib/tickets.sh` would change `/whats-next` on that input, which this ticket must not do; it is left for a later ticket.

Tests after the fixes: `tests/ticket-board.test.sh` 52 cases, all pass; the facts (unedited) and syntax-check tests pass. `drift-check.test.sh` was not re-run, because the follow-up touches no hook or drift-check file; it ran before the first commit (168 passed, 0 failed).
