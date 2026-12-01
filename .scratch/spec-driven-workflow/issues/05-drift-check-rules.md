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
- What happens on a repo that hasn't been conformed yet (no `docs/requirements/`)?
- Should the hook or `/code-review` use requirement statuses, e.g. flag code for a requirement still *proposed*, or an *implemented* requirement whose verification method is "test" but has no test carrying its Requirement ID? Requirements verified by inspection, analysis or demonstration have no test, and that must not count as drift.
