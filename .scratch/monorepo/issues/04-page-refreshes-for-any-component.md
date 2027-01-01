# 04: The page refreshes for any Component

**What to build:** An open Ticket board page is rewritten when a ticket, Spec or map changes in any Component, however deep, and also when a new Component gets its first ticket. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Adding, editing, renaming or deleting a ticket, Spec or map under any Component's `.scratch/` rewrites the page
- [x] A `.scratch/` created after the page was written is picked up
- [x] A change in an ignored folder, a nested repo or a worktree rewrites nothing
- [x] A session whose directory is inside a Component refreshes the root's page
- [x] With no page the hook still does nothing, and with nothing changed it stays within its current cost in a repo with many Components and many files; the trial notes give the times at two sizes
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude as an `/implement-spec` implementer with `mattpocock-skills:tdd`, at the seams the Spec's Testing Decisions agree: the refresh hook and the ticket performance suite. Not reviewed: one review of the whole branch comes later.
- What the hook looks at is listed in `.scratch/.status/watch`: each Component's `.scratch/`, every folder where one could appear, and the ignore files. The page write brings the list up to date and so does the hook, so a Component removed before the first look is still noticed. The rules are in `lib/board-changes.pl`, which replaces the `find` and the perl copy of it in `lib/board-rewrite.sh`.
- A look is one perl process, as the `find` was. git is started as well only when a listed folder or ignore file has changed, or there is no list; a rewrite set off by a new folder can so start 6 processes rather than 5. The perf bounds are unchanged and pass. That suite now proves a look by a `perl` start rather than a `find` one, and its rewrite case touches the Components' tickets too.
- Not followed: an ignore pattern added to git's global excludes file, and a change to `.git/info/exclude` in a worktree, where `.git` is a file.
- **Criterion 6 is left open.** With no page the hook still starts nothing, and the process count with nothing changed is still 1 however many files there are. The time is not what it was: each look stats every Component's `.scratch/` and, to notice a new one, every folder that could hold it, so it grows with Components and folders (not with files). The hook runs in the background, so nothing waits for it.
- Times, Windows laptop, **CPU at 100% from other implementers' suites**, medians of 7 runs. Old is `feat/monorepo-support` before this ticket, which looked in the root's `.scratch/` only.

  | Repo | old `find` alone | new check alone | old hook | new hook |
  | --- | --- | --- | --- | --- |
  | 10 Components, 154 folders, 1,011 files | 0.14 s | 0.37 s | 0.36 s | 0.58 s |
  | 50 Components, 1,254 folders, 10,051 files | 0.16 s | 0.95 s | 0.38 s | 1.30 s |

- Making the list, once per repo and again after an ignore file changes, took 1.1 s and 3.9 s at those sizes. The first `board --html` in a repo pays it.
- If the time matters, the cheaper design to try is to look for new folders only on a prompt and at the end of a turn, not after each tool. A Component's first ticket made by a shell command would then reach the page at the end of the turn.
- `bash tests/all.sh --since feat/monorepo-support`, on the tree with tickets 02 and 03 merged in: every selected suite passed but five `version:` cases of `ticket-board.test.sh`, which list the files beside the page and didn't expect `watch`; `drift-check.test.sh` gave 571 passed, 0 failed. After adding it to that list, `ticket-board.test.sh` passed whole (137 cases).
- **Timed again for ticket 12**, same laptop with no other agents running, current code (b4cbcf7) against `df3d467`, medians of 7 runs, repos of the same shape as above rebuilt by a scratch script. No run rewrote the page.

  | Repo | old `find` alone | new check alone | old hook | new hook |
  | --- | --- | --- | --- | --- |
  | 10 Components, 154 folders, 1,012 files | 0.07 s | 0.11 s | 0.08 s | 0.13 s |
  | 50 Components, 1,254 folders, 10,052 files | 0.07 s | 0.24 s | 0.08 s | 0.25 s |

  Starting bash alone took 0.04 to 0.05 s. Making the list took 0.29 s and 0.88 s. The new hook still costs more than the old one, about 1.6 times at the small size and 3 times at the large, so criterion 6 stays open: whether that is "within its current cost" is the user's call.
- `bash tests/page-check.sh live` passed, before tickets 02 and 03 were merged in. It was run because that group copies the hook's files into a plugin of its own, which now needs `lib/board-changes.pl`. The page and its data are unchanged by this ticket.
- The live-page trial in `docs/agents/trials.md` was not run: the hook's registration is unchanged.
- **After the branch review.** The five names the watch list is read into are spelled out in `lib/board-changes.pl`. No behaviour changed.
- The 6 starts of a rewrite set off by a new folder are left as they are (checked with a temporary perf case: 6 at 25 and 50 tickets, a ticket change 5). The two git starts are the board's file list and the look's ignore query, which ask different things; the three perl starts are the look, the claim and the page write. Saving one means running the rewrite inside the perl process that looks, which changes the path of a look that finds nothing (its idle cost is the user's call) or moves the rewrite program out of `lib/board-rewrite.sh`. Neither is a contained change.
- **Your decision and check.** Are the idle-cost timings above acceptable as "within its current cost"? Read the table timed again for ticket 12 (old hook 0.08 s; new hook 0.13 s at 10 Components and 0.25 s at 50). If they are, tick criterion 6, set this ticket `Status: resolved`, and set `Status: resolved` on `.scratch/monorepo/spec.md`.
- Also known: a rewrite set off by a new folder starts 6 processes against the perf suite's bound of 5. Found in review, not fixed: it needs either an idle-path change or moving the rewrite program out of `lib/board-rewrite.sh`.
- **Decided.** The user accepted the idle-cost timings above on 2027-01-01, so criterion 6 is ticked.
