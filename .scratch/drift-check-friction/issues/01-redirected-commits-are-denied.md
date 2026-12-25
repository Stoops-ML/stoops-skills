# 01: A commit whose output is redirected is denied as unseeable

**What to build:** In `hooks/drift-check.sh`, the command parser takes a redirection for a path: `git commit -m "…" 2>&1 | tail -5` is denied with "can't see what this commit will include", though everything was staged beforehand. Leave a redirection and its target out of the words git gets, in Bash and PowerShell. Fails closed, under `CODING_STANDARDS.md` § Drift check hook: a target that runs a command stays unseeable, since that command could stage more.

Found in a retrospective on 2026-12-25: 17 of 19 agents building tickets in one repo had their first commit denied for this.

**Blocked by:** none

**Status:** ready-for-agent

- [x] A commit followed by `2>&1`, `>`, `>>`, `>|`, `&>`, `&>>`, `<` or `>&2` is checked as the commit alone is: denied with message 1 without an area file or trailer, allowed with one (`tests/drift-check.test.sh`, the `redirection:` cases)
- [x] The same for PowerShell's `2>&1`, `2>$null`, `>`, `>>`, `*>` and `*>&1` (same)
- [x] A path after a redirection is still denied, and so is a target holding `$(…)` or backticks, a process substitution, a here-string and a quoted number before `>` (same)
- [x] `<` and `>` inside a quoted message stay in the message (same)
- [x] A `smoke:` case covers it, so the pre-commit hook runs it
