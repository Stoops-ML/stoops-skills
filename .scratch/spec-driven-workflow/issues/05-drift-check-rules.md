# 05: Drift check rules

Type: grilling
Status: resolved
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

## Answer

Settled by grilling (2026-12-01).

**The hook is mechanical.** It checks paths, the trailer and the message, and never parses requirement statuses. Judgement belongs to `/code-review`.

**Runtime.** Bash plus perl, with `JSON::PP` to parse the hook input. Matcher `Bash|PowerShell`, `onFailure: "block"`.

**When it checks.** Only in repos where `docs/requirements/README.md` exists. Anywhere else it passes silently. Suggesting conform is the what's-next skill's job.

**Which commands.** Only `git commit`. `merge`, `rebase`, `cherry-pick` and `revert` pass, because they replay commits that were already checked. `/code-review` still sees the final diff.

**The rule.** A commit that stages at least one non-exempt file must also change an area file (`docs/requirements/*.md` other than `README.md`), or carry the trailer. Any area file counts. `/code-review` judges whether it was the right one.

**Exempt paths (defaults).** Any path not on this list counts as source.
- Tests: `test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`.
- Lockfiles: `*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `uv.lock`, `Cargo.lock`, `go.sum`.
- Docs: `*.md`, `docs/**`, `.scratch/**`.
- Repo plumbing: `.gitignore`, `.gitattributes`, `.editorconfig`, `.github/**`, `.claude/**`, `LICENSE*`.

Manifests such as `package.json` and `pyproject.toml` are not exempt. A repo adds patterns in `docs/requirements/.drift-ignore` (gitignore syntax, one pattern per line). These add to the defaults and never replace them.

**Trailer.** `Requirements: unchanged — <reason>` must sit in the message's final trailer block. `-` or `--` is accepted in place of the em dash. The reason must be at least three words.

**Commits the hook can't fully see.**
- Denied, with the fix in the message: `git add … && git commit` in one command, `commit -a`, `commit <paths>`, and commits with no `-m`, `-F`, `-C` or `--no-edit` that aren't amends.
- Handled by the hook: with `-F <file>` it reads the file, with `-C <commit>` it reads that commit's message, and with `--amend` it checks `HEAD~1`..index, using the new message or else HEAD's.

**Deny messages.** At most two file names are listed, then "+N more".
1. `Drift check: this commit changes source files (src/a.ts, src/b.ts, +3 more) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer "Requirements: unchanged — <reason>".`
2. `Drift check can't see what this commit will include. Stage files with git add in a separate command, then run git commit -m "…" with no paths and no -a.`
3. `Drift check needs the commit message up front. Pass it with -m or -F (or -C / --no-edit).`
4. `The Requirements trailer must be in the message's final trailer block and give a reason of at least three words: "Requirements: unchanged — <reason>".`

**`CODING_STANDARDS.md` section** (installed by conform, user-owned afterwards):

```markdown
## Requirements

Requirements in `docs/requirements/` must describe the code as it is. See
`docs/requirements/README.md` for the format. When reviewing a range:

1. Read every commit message in full (`git log --format=full <range>`).
2. For each commit with `Requirements: unchanged — <reason>`, read its diff.
   Flag it if the diff changes behaviour a requirement describes, or adds
   observable behaviour no requirement covers. Refactors, renames and
   performance work with the same observable results are fine.
3. For each commit that changes behaviour, check the matching requirement was
   added, changed or retired in that commit, in the right area file.
4. Status:
   - Flag code that lands for a requirement still *proposed*.
   - Flag a requirement *approved* during the range that isn't *implemented*
     by its end.
   - Flag an *implemented* requirement with verification method "test" when no
     test name contains its Requirement ID. Inspection, analysis and
     demonstration need no test.
   - Flag an *implemented* requirement whose pass criterion is still `TBD`.
5. In each area file the range touches:
   - Per requirement: no "shall", more than one behaviour in one statement,
     missing rationale or one that restates the statement.
   - Across the file: contradictions, duplicates, failure behaviour nobody
     specified.
```

**Glossary.** Added **Drift**. No ADR: these rules are cheap to change and wouldn't surprise a future reader.

**Amended** by "Conform skill flow" (06): check 4's third bullet exempts requirements that conform wrote whose existing test hasn't been touched. The exact wording is in 06's answer.
