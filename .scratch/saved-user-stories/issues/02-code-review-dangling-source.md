# 02: `/code-review` flags a `Source:` path that doesn't exist

Status: resolved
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
- Not run as a real `/code-review`. I checked item 6 mechanically on the seeded scratch repo: of the 8 requirements' `Source:` paths, `.scratch/missing/stories.md` (`req-aut-014`) does not exist, and neither does `.scratch/lockout-reset/spec.md` (the other 7). So item 6 flags all 8 there. In the ticket 08 trial repo the lockout-reset spec exists, so only `req-aut-014` would be flagged, but that was not run.
- Review (`/code-review 0245071`) found no standards violations. Its one soft point was that criterion 4 is weakly supported without a real `/code-review` run, which is why that box is unticked.
- Real run: `/code-review` on `aeaf1ac..HEAD` in `stoops-trial-08` (branch `seeded`, rebuilt with the new seed). It raised every seeded fault, including `req-aut-014`'s `Source: .scratch/missing/stories.md`, which it said does not exist (rated a nit). Two earlier runs reviewed `aeaf1ac` itself, so the prompt had to spell out the range. This run did its Standards and Spec passes inline, not as parallel sub-agents, and did not run the tests, so the raised faults are the ones to compare, not its test-failure claims.
- `drift-check.test.sh` not run.
