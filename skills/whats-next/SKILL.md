---
name: whats-next
description: Recommend the single next step in the spec-driven workflow (stoops-skills on top of mattpocock-skills), from the repo's state and the conversation. Use when the user asks what to do next or which skill to use, or when Claude finishes a piece of work and wants to suggest the next step.
---

# What's next

Recommend exactly one next step. Read the repo, read the conversation, walk the table below top to bottom, and stop at the first row that matches. Change nothing. Terms (Spec, Requirements, Area) are defined in the plugin's `GLOSSARY.md`.

## 1. Gather the facts

**Repo.** Run `bash ${CLAUDE_PLUGIN_ROOT}/skills/whats-next/facts.sh` from the repo root. It prints `key=value` lines; its header lists the keys. `setup` follows `${CLAUDE_PLUGIN_ROOT}/references/matt-setup.md`, the same definition `/conform` uses. Don't re-derive what it prints.

**Conversation.** Read what happened in this session. These facts exist only here, and are lost on `/clear`:

- the user is describing something broken
- the user floated a huge, foggy effort, or a scoped idea
- a grilling just finished
- an open question needs a runnable answer (a state model or a UI to poke at)
- implementation just finished, or a build just finished (or went sideways)
- `/code-review` ran on this branch
- `/retro` just ran
- what the user said is done (a ticket, a Spec)

There is no review marker. After a `/clear` nothing says the branch was reviewed, so a branch ahead of main gets `/code-review` again. That is accepted.

## 2. Walk the table

First match wins.

| # | When | Recommends | Started by |
|---|---|---|---|
| 1 | `setup` is not `yes` | `/setup-matt-pocock-skills`, naming the missing signal | user |
| 2 | `conform_partial=yes` | `/conform` (resume) | user |
| 3 | The user is describing something broken | `/diagnosing-bugs` | Claude |
| 4 | `claimed` isn't `none` and `dirty=yes` | `/implement <that ticket>` | user |
| 5 | `conformed=no` | `/conform` | user |
| 6 | Implementation just finished, or `ahead` is above 0, and `/code-review` hasn't run in this session | `/code-review <base>`, with `main` as the base | Claude |
| 7 | `ahead` is above 0 and `/code-review` ran in this session | `/pr` if `remote=yes`, else merge to main | Claude |
| 8 | A build just finished in this session | `/retro` | user |
| 9 | `/retro` just ran in this session | `/clear` | user |
| 10 | `tbd_implemented` isn't `none` | fill in the `TBD` pass criterion in that file | Claude |
| 11 | An open question needs a runnable answer | `/prototype` | Claude |
| 12 | A grilling just finished in this session | `/to-spec` | user |
| 13 | `specs_without_tickets` isn't `none` | `/to-tickets` | user |
| 14 | `frontier` isn't `none` | `/clear`, then `/implement <first frontier ticket>` (or `/implement-spec`) | user |
| 15 | `maps_clear` isn't `none` | `/to-spec` from that map | user |
| 16 | `maps_frontier` isn't `none` | `/wayfinder <that map>` | user |
| 17 | `needs_triage` isn't `none` | `/triage` | user |
| 18 | The user floated a huge, foggy effort | `/wayfinder` (chart a map) | user |
| 19 | The user floated a scoped idea | `/grill-with-docs` | user |
| 20 | Nothing in flight | `/ask-matt` | user |

Notes:

- **Started by.** A skill with `disable-model-invocation` can't be started by Claude: for those, say the user must type it. The column is the default; a skill that appears in the session's skill list for the Skill tool can be started by Claude, and one that doesn't can't. `/clear` and merging are the user's or Claude's by what they are: `/clear` is the user's, a merge is a command Claude can run once the user agrees.
- **Row 6 with a branch.** On `main` itself, `ahead` is 0: row 6 then fires only on "implementation just finished", and its range is the commit before the work began.
- **Row 14.** The first frontier ticket is the first line of `frontier`; open, unblocked, unclaimed, first by number. Loose ticket sets with no `spec.md` and no `map.md` count as a Spec's tickets.
- **Row 18 vs row 19.** A foggy effort is too big for one session; a scoped idea fits in one.

## 3. Warn on disagreement

Before the recommendation, show a warning line for each disagreement between repo and conversation. Never settle one silently, and never pick a side. Examples:

- The conversation says a ticket is done, but its `Status:` isn't `resolved`: "You said ticket NN is done, but its `Status:` is `<status>`. Resolve the ticket file, or say what's left."
- A grilling just finished while `specs_without_tickets` is not `none`: "A Spec without tickets already exists (`<feature>`). Check this grilling isn't the same feature before writing a second Spec."
- The conversation says nothing is built or reviewed, but `ahead` is above 0 with work the conversation doesn't know about: say the branch has commits this conversation didn't make.

A warning doesn't change which row wins; it sits above the recommendation.

## 4. Answer

Output, nothing else (no alternatives, no table, no explanation of the other rows):

```
⚠ <warning>            (zero or more, only when there's a disagreement)

Next: <command>
Why: <one line>
Started by: <you type it | Claude can run it>
```

For a user-only skill, write `Started by: you; type it, Claude can't start it`. Name the real ticket, map or Spec from the facts, never a placeholder.
