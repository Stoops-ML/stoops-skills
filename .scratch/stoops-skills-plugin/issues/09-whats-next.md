# 09: `/whats-next`: the decision table

**What to build:** `/whats-next`, invoked by the user or by Claude, recommends exactly one next step: a command, a one-line reason, and whether the user or Claude starts it. It walks the spec's ordered table using facts from the repo and the conversation, and the first match wins. When the repo and the conversation disagree, it shows a warning above the recommendation. The working prototype on branch `prototype/whats-next` is the starting point.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/whats-next` skill; user stories 87–95; Further Notes on the shared setup detection).

**Blocked by:** 05 (`/conform`: prerequisite and install commit)

**Status:** ready-for-agent

- [ ] The skill is invocable by both the user and Claude (not `disable-model-invocation`). There is no Stop hook
- [ ] It implements all 20 rows of the spec's table in order, first match wins
- [ ] Output is one command, a one-line reason, and who starts it, never alternatives. User-only skills say that the user must type them
- [ ] Row 1 uses the shared Matt-setup definition from 05. Row 2 detects a part-way conform from `.scratch/conform/progress.md` and the pending block
- [ ] Repo facts read: setup, conform state, ticket `Status:` lines, Specs, maps, `needs-triage` issues, `TBD` criteria on *implemented* requirements, branch vs main, and whether a remote exists
- [ ] A repo/conversation disagreement (e.g. the conversation says a ticket is done but its `Status:` isn't `resolved`) shows a warning above the recommendation
- [ ] After `/clear`, a branch ahead of main gets `/code-review` again (no review marker), as the spec accepts
- [ ] Scripted trial: one scratch-repo state (plus conversation setup) per row, confirming the first matching row wins, plus at least one disagreement case
