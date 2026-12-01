# 06: Conform skill flow

Type: grilling
Status: open
Blocked by: 03, 04

## Question

How does the conform skill take an existing repo onto the spec-driven workflow?

- How does it divide the repo into areas, and does the user approve the area list before any drafting?
- In what order does it draft and review areas, and how does it fit across several sessions on a large repo (does it leave a progress file)?
- How does it find existing IDs to keep as Legacy IDs (tests, docs, commit messages, tracker references)?
- What does it do when the code and the existing docs or tests disagree about behaviour?
- What happens when it's run again on a repo that's already partly or fully conformed?
- How does it install the conventions from "How a ticket carries the requirements-first step" (04): the `## Stoops skills: Requirements` section in `CLAUDE.md`, the format in `docs/requirements/README.md`, and the `## Requirements` section in `CODING_STANDARDS.md` (creating the file if it's missing, merging if one exists)? How does it update them when the plugin's versions change?
- From "Drift check rules" (05): the hook switches on once `docs/requirements/README.md` exists, so at what point in conform should that file be written (before drafting, or only once the first area is reviewed)? Should conform seed `docs/requirements/.drift-ignore` with repo-specific patterns it detects (generated code, vendored dirs, fixtures)? The `CODING_STANDARDS.md` text to install is in 05's answer.
