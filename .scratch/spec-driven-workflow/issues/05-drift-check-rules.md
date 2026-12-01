# 05: Drift check rules

Type: grilling
Status: open
Blocked by: 02

## Question

What exactly does the drift-check hook enforce?

- What's on the default exempt-path list, and can a repo extend it (where is it configured)?
- What's the exact trailer syntax, and does the hook require a non-empty reason?
- What counts as "touching Requirements": any change under `docs/requirements/`, or a change to the area that the changed source belongs to?
- How does `/code-review` check that a `Requirements: unchanged` reason is true?
- What does the hook do with commits it can't fully see at PreToolUse time (ticket 02): `git add … && git commit`, `commit -a`, `commit <paths>`, and commits with no `-m`/`-F`/`-C`/`--no-edit`? Deny and ask Claude to stage first and pass the message inline?
- What is the hook written in: bash plus perl (works on this machine as-is), or a runtime the user must install?
- What happens on a repo that hasn't been conformed yet (no `docs/requirements/`)?
- Should the hook or `/code-review` use requirement statuses, e.g. flag code for a requirement still *proposed*, or an *implemented* requirement whose verification method is "test" but has no test carrying its Requirement ID? Requirements verified by inspection, analysis or demonstration have no test, and that must not count as drift.
- From "How a ticket carries the requirements-first step" (04): the requirement update lands in the same commit as its code, so the hook checks each commit on its own. A multi-commit ticket's middle commits use the `unchanged` trailer. Should `/code-review` check that a requirement which was *approved* mid-branch ends the branch *implemented*? What exact wording goes in the `## Requirements` section of `CODING_STANDARDS.md`?
- From "Requirements file format" (03): what exact checks does `/code-review` run on touched area files? Per requirement: missing "shall", compound statement, missing or restating rationale, `TBD` pass criterion on an *implemented* requirement. Across the set: contradictions, duplicates, uncovered failure behaviour.
