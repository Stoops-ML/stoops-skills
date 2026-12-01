# Working in this repo

## Tests

- `tests/drift-check.test.sh`: the drift check hook, at one seam. Slow (about two minutes): run it in the background, or filter by case name (`bash tests/drift-check.test.sh smoke:`).
- `tests/templates.test.sh`: the installed templates and the `/conform` skill's links to them. Fast.
- A pre-commit hook (`.claude/hooks/syntax-check.sh`) runs the shell syntax check and the `smoke:` cases before every commit Claude makes.

## Trials of `/conform`

Skills are prompts, so they are tried in a scratch repo, not unit-tested.

1. `bash tests/conform-trial-setup.sh <new-directory>` builds the scratch repo (`--no-setup` leaves out Matt's setup).
2. Run the skill there. A nested `claude -p` run needs the user's approval, and the permission classifier refuses it in auto mode; the fallback is to follow `skills/conform/SKILL.md` by hand in the scratch repo, stating that in the ticket.
3. `bash tests/conform-trial-check.sh <repo> <code> <area-file> <reviewed-source> <pending-source>` checks the mechanical facts. Comparing the requirements and their statuses against the spec stays manual.

## `/implement` then review

`/implement` asks for a review before the commit, but `/code-review` needs a fixed point and an uncommitted diff against `HEAD` is empty. So:

1. Note the base before starting: `git rev-parse HEAD`.
2. Implement and run the tests.
3. Commit the work.
4. Review with the base as the fixed point: `/code-review <base>`.
5. Fix what the review finds in a follow-up commit.
