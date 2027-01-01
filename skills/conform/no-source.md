# No source

Read from step 1 of `/conform` on a first run. Terms are in the plugin's `GLOSSARY.md`.

## Test

A repo has no source when, after matching `git ls-files` against the `DEFAULT_EXEMPT` gitignore-style patterns in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh` and the test-file patterns it loads from `${CLAUDE_PLUGIN_ROOT}/lib/test-patterns.gitignore`, no tracked path outside a `.scratch/` (at any depth) is left over. A repo with only docs and config counts. No flag or question is involved.

If the repo has source, return to `SKILL.md` and carry on with step 2.

## What changes

No Components are proposed, whatever subfolders there are: the install is the root's alone.

Skip steps 2, 3, 4 and 6 (no Areas, `.drift-ignore` patterns, Legacy IDs or legacy requirements docs to propose, and no Area to draft), go to step 5, and make it the same single commit with these differences:

- `docs/requirements/README.md`: replace the whole `{{AREA_ROWS}}` line with nothing, so the Area table is its header and separator rows only.
- `docs/requirements/.drift-ignore`: a header comment only (what the file is for: gitignore-syntax patterns the drift check skips). No `# conform: pending areas` block.
- No `.scratch/conform/progress.md`. A re-run then reads the repo as fully conformed and, at an equal format version, says there is nothing to do (step 7).
- Commit message body: `No source yet; no Areas.`
- The ADR pass (step 8) still runs after the install commit, so decisions recorded before code are conformed. With no `progress.md` it records nothing; it lists duplicate numbers in its report instead.

## Report

After the commit, report: the drift check is on now; the first commit that stages source needs a requirements change, or the `Requirements: unchanged — <reason>` trailer (a scaffold such as `npm init` uses the trailer); `/to-spec` proposes the first Area when the first idea reaches it. Use this report in place of step 5's.
