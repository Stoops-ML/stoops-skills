Spec: .scratch/conform-retire-legacy-docs/spec.md

1. As a user conforming a repo, I want conform to propose which documents are legacy requirements docs during the install, so that the list is settled before any Area is drafted.
2. As a user, I want the proposal built from the paths that hold my confirmed Legacy ID tokens and from doc directories such as `docs/specs/`, so that I don't have to hunt for them myself.
3. As a user, I want to edit the proposed list before it is recorded, so that a doc I want to keep is never on it.
4. As a user, I want the confirmed list recorded in `progress.md` under `## Legacy requirements docs` with a state, so that a later session knows what to retire.
5. As a user, I want feature Specs (the one-off kind under `.scratch/`) never treated as legacy requirements docs, so that conform doesn't touch the workflow's own files.
6. As a user conforming a repo with no source, I want the legacy requirements docs step skipped, so that I'm not asked questions with no answers.
7. As a user reviewing a drafted Area, I want each requirement drawn from a doc to carry `Source: <path> @ <sha>`, so that its origin stays readable after the doc is deleted.
8. As a user, I want `<sha>` to be the commit the doc was read at, so that the pinned text is what the requirement was actually drawn from.
9. As a user with a repo conformed at v4, I want the upgrade to v5 to append ` @ <sha>` to each bare `Source:` path that names a legacy requirements doc, so that my existing requirements survive the delete too.
10. As a user, I want that `<sha>` to be the commit that added the `Source:` line, so that it points at the doc as it was when the requirement was drafted.
11. As a reader of the Requirements README, I want the `Source` rule to state that appending a commit pin is the one allowed change to an existing entry, so that the append-only rule stays clear.
12. As a user who just approved the last pending Area, I want conform to offer the retire step straight away, so that I don't have to remember to re-run.
13. As a user who stops after the last Area, I want a later `/conform` re-run to offer the retire step, so that nothing is lost by stopping.
14. As a user who wants to keep the docs, I want to decline the retire step and have that remembered as `kept`, so that re-runs stop asking.
15. As a user who declined earlier, I want to be able to ask conform to retire the docs later, so that `kept` isn't permanent.
16. As a user whose repo was conformed before v5 and has no recorded list, I want the retire step to propose one using the same rules as the install, so that older repos can retire their docs too.
17. As a user, I want conform to list each section of each doc that no requirement covers, so that I see what would be lost.
18. As a user, I want to answer each uncovered section with ADR, requirement or discard, so that I decide what is kept.
19. As a user, I want nothing deleted until every uncovered section has an answer, so that content is never dropped by accident.
20. As a user, I want my answers recorded in `progress.md` as I give them, under `State: drafted`, so that a lost session resumes where I stopped.
21. As a user answering "ADR", I want the ADR written with the next free number in the format the ADR pass enforces, so that it fits the existing ADRs.
22. As a user with no `docs/adr/` directory, I want conform to create it starting at `0001` on the first ADR, so that the answer is never blocked.
23. As a user answering "requirement", I want it written as `proposed` in the matching reviewed area file, with `Source: <doc path> @ <sha>`, so that it enters the normal lifecycle.
24. As a user, I want the new ADRs and requirements in one commit before the delete, so that the delete commit holds only deletions and link fixes.
25. As a user, I want a `needs-triage` ticket listing the new `proposed` requirements, so that someone picks up their implementation.
26. As a user, I want content that matches no Area listed in the same ticket, flagged as needing an Area, so that it isn't forced into the wrong one.
27. As a user, I want the remaining `## Open items` from `progress.md` (including stale docs that are not legacy requirements docs) moved into that ticket, so that they survive `progress.md` being removed.
28. As a user, I want conform to show the final list of files to delete and wait for an explicit yes, with no way to skip that, so that nothing is deleted without my approval.
29. As a user, I want conform to find links to the docs being deleted (in ADRs, READMEs, instructions files, code comments) and propose a fix for each, so that no link breaks.
30. As a user, I want each fix to point either at `<path> @ <sha>` or at the requirement that replaced the content, whichever fits, so that the reader lands somewhere useful.
31. As a user, I want mentions of Legacy IDs such as `SPEC-FLIGHT-009` left as they are, so that they keep tracing through the requirements that carry them.
32. As a user, I want the deletions, link fixes and removal of `progress.md` in one commit, so that the history shows exactly when the docs were retired.
33. As a user whose legacy doc is a file the drift check doesn't exempt (such as a `.docx` or a `.pdf` outside `docs/`), I want the delete commit to carry `Requirements: unchanged — legacy requirements docs retired`, so that the drift check lets it through.
34. As a user whose deleted docs are all exempt, I want no trailer, so that the commit message stays clean.
35. As a user, I want conform finished once `progress.md` is gone, so that a re-run reads the repo as fully conformed.
36. As a user, I want stale docs that aren't legacy requirements docs (user guides, how-tos) never deleted by conform, so that the feature stays narrow.
37. As a user asking `/whats-next`, I want it to recommend `/conform` when every Area is reviewed and the retire step is `pending` or `drafted`, so that the last step isn't forgotten.
38. As a user who chose `kept`, I want `/whats-next` not to recommend the retire step, so that my decision is respected.
