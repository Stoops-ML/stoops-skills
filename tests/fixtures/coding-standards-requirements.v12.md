## Requirements

Requirements in `docs/requirements/` must describe the code as it is. See
`docs/requirements/README.md` for the format. When reviewing a range:

1. Read every commit message in full (`git log --format=full <range>`).
2. For each commit with `Requirements: unchanged — <reason>`, read its diff.
   Flag it if the diff changes behaviour a requirement describes, or adds
   observable behaviour no requirement covers. Refactors, renames and
   performance work with the same observable results are fine.
   For each commit with `Requirements: restored — req-xxx-nnn`, read its diff
   too. Flag it if the requirement's text no longer matches what the code now
   does, or the diff changes behaviour that requirement doesn't describe.
3. For each commit that changes behaviour, check the matching requirement was
   added, changed or retired in that commit, in the right area file.
4. Status:
   - Flag code that lands for a requirement still *proposed*.
   - Flag a requirement *approved* during the range that isn't *implemented*
     by its end.
   - Flag an *implemented* requirement with verification method "test" when no
     test name contains its Requirement ID, unless its Source is
     `conform (…)` and the named test hasn't been touched in the range.
     Inspection, analysis and demonstration need no test.
   - Flag an *implemented* requirement whose pass criterion is still `TBD`.
5. In each area file the range touches:
   - Per requirement: no "shall", more than one behaviour in one statement,
     missing rationale or one that restates the statement.
   - Across the file: contradictions, duplicates, failure behaviour nobody
     specified.
6. In each area file the range touches, flag a requirement whose `Source:`
   names a path that does not exist. Skip `Source:` values of the form
   `conform (…)`, which are not paths, and area files the range does not touch.
