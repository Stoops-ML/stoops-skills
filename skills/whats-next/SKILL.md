---
name: whats-next
description: Recommend the single next step in the spec-driven workflow (stoops-skills on top of mattpocock-skills), from the repo's state and the conversation. Use when the user asks what to do next or which skill to use, or when Claude finishes a piece of work and wants to suggest the next step.
---

# What's next

Recommend exactly one next step. Read the repo, read the conversation, walk the table below top to bottom, and stop at the first row that matches. Terms (Spec, Requirements, Area) are defined in the plugin's `GLOSSARY.md`.

## 1. Gather the facts

**Repo.** Run `bash ${CLAUDE_PLUGIN_ROOT}/skills/whats-next/facts.sh` from the repo root. It prints `key=value` lines; its header lists the keys. `setup` follows `${CLAUDE_PLUGIN_ROOT}/references/matt-setup.md`, the same definition `/conform` uses. Don't re-derive what it prints.

**Conversation.** Read what happened in this session. These facts exist only here, and are lost on `/clear`:

- the user is describing something broken
- the user floated a huge, foggy effort, or a scoped idea
- a grilling just finished
- an open question needs a runnable answer (a state model or a UI to poke at)
- implementation just finished, or a build just finished (or went sideways)
- which range each review in this session covered, the branch tip it reviewed, whether its reviewers were shown uncommitted work, and which later commits only fix its findings. `/mattpocock-skills:code-review <base>` and the built-in `/code-review <base>..HEAD` cover the range; a built-in `/code-review` of one commit does not count (given a bare commit, the built-in reviews that commit alone)
- `/retro` just ran
- what the user said is done (a ticket, a Spec)

There is no review marker. After a `/clear` nothing says a review happened, so row 6 recommends the review again.

## 2. Walk the table

First match wins.

| # | When | Recommends |
|---|---|---|
| 1 | `setup` is not `yes` | `/setup-matt-pocock-skills`, naming the missing signal |
| 2 | `conform_partial=yes` | `/conform` (resume) |
| 3 | The user is describing something broken | `/diagnosing-bugs` |
| 4 | `claimed` isn't `none` and `dirty=yes` | `/implement <that ticket>` |
| 5 | `conformed=no` | `/conform` |
| 6 | Implementation just finished, or there is a range in flight, and no review in this session covered it as it is now | `/mattpocock-skills:code-review <base>`, with the range's base (not the plain `/code-review`, which reads a bare `<base>` as one commit) |
| 7 | There is a range in flight and a review in this session covered it as it is now | On a branch: if the range's ticket isn't resolved yet, first commit its `Status: resolved` on the branch, then `/pr` if `remote=yes`, else merge to main. On `main`: push `main`, then `/pr` |
| 8 | A build just finished in this session | `/retro` |
| 9 | `/retro` just ran in this session | `/clear` |
| 10 | An open question needs a runnable answer | `/prototype` |
| 11 | A grilling just finished in this session, other than one run inside `/triage` (its agent brief is already the issue's contract) | `/to-spec` |
| 12 | `specs_without_tickets` isn't `none` | `/to-tickets` |
| 13 | `frontier` isn't `none` | `/clear`, then `/implement <first frontier ticket>` (or `/implement-spec`) |
| 14 | `conform_partial=no` and `conform_retire` is `pending` or `drafted` | `/conform` (retire the legacy requirements docs) |
| 15 | `broken_traces` is a number, and `claimed` and `frontier` are both `none` | fix the broken traces: `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` lists them |
| 16 | `maps_clear` isn't `none` | `/to-spec` from that map |
| 17 | `maps_frontier` isn't `none` | `/wayfinder <that map>` |
| 18 | `needs_triage` isn't `none` | `/triage` |
| 19 | The user floated a huge, foggy effort | `/wayfinder` (chart a map) |
| 20 | The user floated a scoped idea | `/grill-with-docs` |
| 21 | Nothing in flight | `/ask-matt` |

Notes:

- **Who starts it.** Claude can start a skill only if it appears in the session's skill list for the Skill tool; one with `disable-model-invocation` doesn't, so the user types it. `/clear` is always the user's. A merge is a command Claude can run once the user agrees.
- **Rows 6 and 7.** The range in flight depends on `branch`:
  - On a branch other than `main` (or `master`), with `ahead` above 0: `main..HEAD`, base `main`. Commits on `main` that its upstream lacks are left for when you are back on `main`.
  - On `main`, with `unpushed` above 0: `<upstream>..main`, base the `upstream` (such as `origin/main`). These are commits merged into local `main` but not pushed, often merged before review.
  - Otherwise there is none.

  "Covered it as it is now": the range is a reviewed range (`GLOSSARY.md`). Every change in it was either shown to a review in this session or made only to fix that review's findings. A commit that only changes `Status:` lines in ticket or spec files (the resolve commit) doesn't count against it.

  - **Shown to it.** What the reviewers were given counts, not which command ran. A review made before a commit counts for that commit when its reviewers saw the uncommitted work and nothing changed afterwards but fixes to its findings. One that compared only `<base>...HEAD` never saw that work.
  - **Fixes.** Commits made only to fix a review's findings stay covered, including a subagent's fixes and the merge that brings them in (as at the end of `/implement-spec`). Findings left unfixed don't undo the review. Anything else in such a commit, or in a later one, makes the range unreviewed again.
  - **Several reviews** of adjoining parts add up to cover the whole range. A gap between them doesn't.
  - **In doubt** about what a review saw or what a commit changed, treat the range as unreviewed.
- **Row 13.** The first frontier ticket is the first entry of `frontier` (space-separated): `ready-for-agent` or with no triage role, unblocked, unclaimed, first by number within a feature. Issues still at `needs-triage`, `needs-info` or `ready-for-human` are not frontier; triaged `/conform` issues are. Loose ticket sets with no `spec.md` and no `map.md` count as a Spec's tickets.
- **Row 14.** The last step of conforming, retiring the legacy requirements docs, isn't done; a `/conform` re-run offers it (its "When to offer", step 9). It comes after the work in hand and the ready tickets, since retiring docs is rarely urgent. `conform_retire=blocked` means tickets must land first, so the row doesn't match.
- **The traces note.** Traces already broken shouldn't derail the work in hand. When `broken_traces` isn't `none` and a row other than 15 wins, add a `Note:` line to the answer (section 4): `Note: <n> broken traces` for a number, `Note: the trace check failed: <reason>` for an `error (<reason>)` value. Show an error value only as that note.
- **Row 19 vs row 20.** A foggy effort is too big for one session; a scoped idea fits in one.

## 3. Warn on disagreement

Before the recommendation, show a warning line for each disagreement between repo and conversation. Never settle one silently, and never pick a side. Examples:

- The conversation says a ticket is done, but its `Status:` isn't `resolved`: "You said ticket NN is done, but its `Status:` is `<status>`. Resolve the ticket file, or say what's left."
- A grilling just finished while `specs_without_tickets` is not `none`: "A Spec without tickets already exists (`<feature>`). Check this grilling isn't the same feature before writing a second Spec."

A warning doesn't change which row wins; it sits above the recommendation.

## 4. Answer

Output, nothing else (no alternatives, no table, no explanation of the other rows):

```
⚠ <warning>            (zero or more, only when there's a disagreement)

Next: <command>
Why: <one line>
Started by: <you type it | Claude can run it>
Note: <traces note>    (zero or one, see "The traces note")
```

Name the real ticket, map or Spec from the facts, never a placeholder.
