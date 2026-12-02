# 02: `/code-review` flags a `Source:` path that doesn't exist

Status: ready-for-agent
Blocked by: 01

## What to build

When `/code-review` reviews a range that touches an area file, it flags any requirement there whose `Source:` names a path that does not exist, so a broken trace to the stories file is caught before it ships. `Source:` values of the form `conform (…)` are not paths and are skipped, and requirements in area files the range does not touch are not checked. The check lives in the installed coding-standards text for the Requirements section.

## Acceptance criteria

- [x] The coding-standards template tells the review to flag a nonexistent `Source:` path in each touched area file, skipping `conform (…)` sources and untouched area files.
- [x] `tests/templates.test.sh` checks the new text and passes.
- [x] The conventions-trial seed gains one fault on its own commit: a requirement whose `Source:` names a stories file that does not exist.
- [x] Trial notes added to this ticket: `/code-review` run on the seeded range raises the new fault along with the existing ones (`/code-review` can be followed as written), saying so if followed by hand.

## Trial notes

- `bash tests/templates.test.sh` passes (it checks three phrases of the new item 6 in the coding-standards text).
- Seed: `conventions-trial-seed.sh` was run on a minimal conformed scratch repo. The new commit "Approve lock time (req-aut-014)" adds a requirement with `Source: .scratch/missing/stories.md`, which does not exist there. Manual check, not a script.
- Not run as a real `/code-review`. I applied item 6 by hand to the seeded range: `authentication.md` is touched and `req-aut-014`'s Source path is absent, so it would be flagged. The minimal scratch repo has no `.scratch/lockout-reset/spec.md` either, so there the older seeded requirements would be flagged too. In the ticket 08 trial repo that file exists, so only `req-aut-014` would be.
- `drift-check.test.sh` not run.
