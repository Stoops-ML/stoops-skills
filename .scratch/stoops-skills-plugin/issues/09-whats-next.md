# 09: `/whats-next`: the decision table

**What to build:** `/whats-next`, invoked by the user or by Claude, recommends exactly one next step: a command, a one-line reason, and whether the user or Claude starts it. It walks the spec's ordered table using facts from the repo and the conversation, and the first match wins. When the repo and the conversation disagree, it shows a warning above the recommendation. The working prototype on branch `prototype/whats-next` is the starting point.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/whats-next` skill; user stories 87–95; Further Notes on the shared setup detection).

**Blocked by:** 05 (`/conform`: prerequisite and install commit)

**Status:** ready-for-agent

- [x] The skill is invocable by both the user and Claude (not `disable-model-invocation`). There is no Stop hook
- [x] It implements all 20 rows of the spec's table in order, first match wins
- [x] Output is one command, a one-line reason, and who starts it, never alternatives. User-only skills say that the user must type them
- [x] Row 1 uses the shared Matt-setup definition from 05. Row 2 detects a part-way conform from `.scratch/conform/progress.md` and the pending block
- [x] Repo facts read: setup, conform state, ticket `Status:` lines, Specs, maps, `needs-triage` issues, `TBD` criteria on *implemented* requirements, branch vs main, and whether a remote exists
- [x] A repo/conversation disagreement (e.g. the conversation says a ticket is done but its `Status:` isn't `resolved`) shows a warning above the recommendation
- [x] After `/clear`, a branch ahead of main gets `/code-review` again (no review marker), as the spec accepts
- [x] Scripted trial: one scratch-repo state (plus conversation setup) per row, confirming the first matching row wins, plus at least one disagreement case

## Comments

**Honesty note: the table was walked by hand, not run by the skill.** A nested `claude -p` run is refused in auto mode, so I followed `skills/whats-next/SKILL.md` as a careful reader would. The repo half is tested for real: `tests/whats-next-facts.test.sh` builds scratch repos and checks every `key=value` line that `skills/whats-next/facts.sh` prints (33 cases, all pass). The conversation half and the row order are checked below by hand. Re-run with the real skill when convenient.

One state per row. Each state also holds the facts of every later row, so a pass shows the first match won over them.

| # | Repo facts | Conversation | Expect |
|---|---|---|---|
| 1 | `setup=no (missing: issue tracker doc)`, plus everything below | bug described, idea floated | row 1, user |
| 2 | setup yes, `conform_partial=yes` | bug described | row 2, user |
| 3 | `conformed=no`, claimed and dirty | "login throws" | row 3, Claude |
| 4 | `claimed` set, `dirty=yes`, `conformed=no`, ahead 2 | quiet | row 4, `/implement` that ticket |
| 5 | `conformed=no`, ahead 2, `tbd_implemented` set | quiet | row 5 |
| 6 | conformed, ahead 2 | implementation just finished, no review | row 6 |
| 6b | conformed, ahead 2, after `/clear` | empty | row 6 again, as accepted |
| 7a | conformed, ahead 2, `remote=yes` | `/code-review` ran | row 7, `/pr` |
| 7b | same, `remote=no` | `/code-review` ran | row 7, merge to main |
| 8 | ahead 0, `tbd_implemented` set | build just finished | row 8, user |
| 9 | ahead 0, `tbd_implemented` set | `/retro` just ran | row 9, `/clear` |
| 10 | `tbd_implemented` set, `frontier` set | runnable question open | row 10, Claude |
| 11 | `frontier` set, `needs_triage` set | runnable question open | row 11, Claude |
| 12 | `frontier` set | grilling just finished | row 12 |
| 13 | `specs_without_tickets` set, `frontier` set | quiet | row 13 |
| 14 | `frontier` set, maps and triage set | quiet | row 14 |
| 15 | `maps_clear` set, triage set | quiet | row 15 |
| 16 | `maps_frontier` set, triage set | foggy effort floated | row 16 |
| 17 | `needs_triage` set | foggy effort floated | row 17 |
| 18 | all repo facts none | foggy effort floated | row 18 |
| 19 | all repo facts none | scoped idea floated | row 19 |
| 20 | all repo facts none | quiet | row 20, `/ask-matt` |
| D1 | `claimed` set, `dirty=no` | "ticket 03 is done" | warning above row 20 (not row 4: nothing uncommitted) |
| D2 | `specs_without_tickets` set | grilling just finished | row 12, with a warning that a Spec without tickets exists |

Result: every case lands on its expected row. Slips found while writing: `/conform` is `disable-model-invocation`, so the prototype's "Claude or user" was wrong and the table says the user types it (rows 2 and 5). Row 4 needs `dirty` computed outside the claimed ticket's own file, since claiming edits that file; `facts.sh` does that.
