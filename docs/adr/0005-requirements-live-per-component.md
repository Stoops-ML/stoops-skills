# Requirements live per Component, with one install per repo

In a monorepo each Component keeps its own Requirements under its own `docs/requirements/`, so they travel with the code, ADRs and tickets of that part. The repo is still installed once: the root requirements README switches the workflow on and alone holds the format, the conventions and the version marker, while a Component's README holds its Area table and nothing else. The checks read all the tables as one set, so Area codes and Requirement IDs are unique across the repo. Paths in a Component's table are relative to the Component (where [ADR 0004](0004-areas-own-source-paths.md) says the repo root, it means the root's table), so an Area can't claim a file outside it, and moving a Component breaks nothing inside it. The same holds for what answers and what is exempt: a source file no Area claims is answered by an area file of its own Component only, and a Component's drift ignore file reaches only the files that belong to it.

## Considered Options

- **A single root folder for every Requirement**: one place to read and check, but a part's Requirements sit away from its code, ADRs and tickets, and every path in the table repeats the Component's.
- **A separate install per Component**: each part could move to a new format on its own, but there would be several version markers and copies of the conventions to keep in step, several drift checks to run, and nothing to keep a Requirement ID unique.
