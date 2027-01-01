## Requirements

Requirements in `docs/requirements/` must describe the code as it is. See
`docs/requirements/README.md` for the format. In a monorepo, each Component's
`docs/requirements/` holds its own, and the paths written there are relative to
the Component. When reviewing a range:

1. Read every commit message in full (`git log --format=full <range>`).
2. For each commit with `Requirements: unchanged — <reason>`, or
   `unchanged (xxx) — <reason>` for the source of Area `xxx` alone, read its
   diff.
   Flag it if the diff changes behaviour a requirement describes, or adds
   observable behaviour no requirement covers. Refactors, renames and
   performance work with the same observable results are fine.
   For each commit with `Requirements: restored — req-xxx-nnn`, read its diff
   too. Flag it if the requirement's text no longer matches what the code now
   does, or the diff changes behaviour that requirement doesn't describe.
3. For each commit that changes behaviour, check the matching requirement was
   added, changed or retired in that commit, in the right area file: one of the
   Component that carries it out, and one at the root only when no Component
   holds the code or two or more carry it out jointly.
4. Status:
   - Flag code that lands for a requirement still *proposed*.
   - Flag a requirement still *approved* at the end of the range when code for
     it also lands in the range: code written or changed to satisfy it, not a
     refactor or a Citation alone. With no such code in the range, *approved*
     is fine.
   - Flag an *implemented* requirement with verification method "test" whose
     pass criterion, other than `TBD`, names no test that exists. Inspection,
     analysis and demonstration need no test.
   - Flag a test added in the range that checks a requirement, listed in its
     Verification or not, when its name lacks its Requirement ID, whatever its
     `Source:`. Tests that existed before the range keep their names; one
     renamed in the range counts as added.
   - Flag an *implemented* requirement whose pass criterion is still `TBD`.
5. In each area file the range touches:
   - Per requirement: no "shall", more than one behaviour in one statement,
     missing rationale or one that restates the statement.
   - Across the file: contradictions, duplicates, failure behaviour nobody
     specified.
6. In each area file the range touches, flag a requirement whose `Source:`
   names a path that does not exist. A `Source:` line may hold several values,
   each added after `; `; judge each one. A path is read from the area file's
   Component (the root for a root area file). A `<path> @ <sha>` value passes
   when `git show <sha>:./<path>`, run from that Component's folder, reads it,
   even if the file is since deleted (if the folder has moved since `<sha>`, use
   its path at that commit), and is flagged when it can't. Skip values of the form `conform (…)` and `fix: …`, which are not
   paths, and area files the range does not touch.
7. When an Area table (the root's or a Component's) gives any Area `Paths`,
   flag a source file added in the range that no Area's Paths claim. Tests,
   docs, lockfiles, repo plumbing, files under any `.scratch/` or a Component's
   `docs/`, and files that the root's or their Component's `.drift-ignore`
   matches are not source.
