# 07: What's-next decision table

Type: prototype
Status: resolved
Blocked by: 04

## Question

How should what's-next behave? Prototype a rough decision table: each detectable state (no glossary, grilling just finished, spec with no tickets, open tickets on the frontier, a ticket done with no review, a branch ready for a PR, a repo not yet conformed, …) paired with the skill it recommends and the one-line reason it gives. React to it, to settle:

- Which states it detects from the repo, and which only from the conversation.
- Whether it recommends one next step, or one step plus alternatives.
- How it covers Matt's on-ramps (`/triage`, `/diagnosing-bugs`, `/wayfinder`) as well as the main flow.

## Answer

Settled by prototype (2026-12-01). Prototype: `.scratch/spec-driven-workflow/prototypes/whats-next.PROTOTYPE.html` on branch `prototype/whats-next` (not merged).

**One step, never alternatives.** What's-next walks an ordered rule table and recommends the first rule that matches: a command, a one-line reason, and who starts it (most of Matt's skills can only be typed by the user).

**The decision table** (first match wins):

| # | When | Recommends | Facts from |
|---|---|---|---|
| 1 | Matt's setup not run | `/setup-matt-pocock-skills` (user) | repo |
| 2 | Conform stopped part-way | `/conform` (resume) | repo |
| 3 | User is describing something broken | `/diagnosing-bugs` | conversation |
| 4 | A ticket is claimed with uncommitted changes | `/implement <that ticket>` | repo |
| 5 | Not conformed | `/conform` | repo |
| 6 | Implementation just finished, or branch ahead of main, and not reviewed in this session | `/code-review` | both |
| 7 | Branch ahead of main and reviewed in this session | `/pr` if there's a remote, else merge to main | both |
| 8 | A build just finished in this session | `/retro` | conversation |
| 9 | `/retro` just ran in this session | `/clear` | conversation |
| 10 | An *implemented* requirement still says `TBD` | fill in the pass criterion | repo |
| 11 | An open question needs a runnable answer | `/prototype` | conversation |
| 12 | A grilling just finished in this session | `/to-spec` | conversation |
| 13 | A Spec has no tickets | `/to-tickets` | repo |
| 14 | A Spec has frontier tickets | `/clear`, then `/implement <first frontier ticket>` (or `/implement-spec`) | repo |
| 15 | A wayfinder map has no open tickets and no Spec | `/to-spec` from the map | repo |
| 16 | A wayfinder map has frontier tickets | `/wayfinder <map>` | repo |
| 17 | `needs-triage` issues exist | `/triage` | repo |
| 18 | User floated a huge, foggy effort | `/wayfinder` (chart) | conversation |
| 19 | User floated a scoped idea | `/grill-with-docs` | conversation |
| 20 | Nothing in flight | `/ask-matt` | — |

**Repo vs conversation.** Repo facts: setup, conform state, ticket `Status:` lines, Specs with or without tickets, wayfinder maps, `needs-triage` issues, `TBD` pass criteria, branch vs main, git remote. Conversation-only facts: a bug being described, a grilling / implementation / build / `/retro` / `/code-review` that just happened, an open runnable question, a new idea (scoped or foggy). Conversation facts are lost on `/clear`; that's accepted. In particular there's no review marker, so after a `/clear` a branch ahead of main gets `/code-review` suggested again.

**Disagreements** between the two are shown as a warning above the recommendation, never settled silently: e.g. the conversation says a ticket is done but its `Status:` line isn't `resolved`; or a grilling just finished while a Spec without tickets already exists (same feature twice?).

**On-ramps.** `/diagnosing-bugs` ranks just below setup and conform-resume, above a half-done ticket. An existing wayfinder map comes after Spec work. `/triage` and charting a new map rank low: they start new work, so in-flight work goes first. `/retro` runs before `/clear` (Matt: retro in the session it looks back on), then `/clear`, then `/ask-matt` once nothing is in flight.
