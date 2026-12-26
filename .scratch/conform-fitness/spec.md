Status: ready-for-agent

# Areas own source paths, and close the gaps a review and a fresh-agent trial found

## Problem Statement

The plugin promises that the documented Requirements always match the code. A review of the plugin, and a `/conform` trial run by an agent that had not seen how it was built, found places where it doesn't keep that promise:

- Any area file answers for any source change. A change to sign-in code passes the drift check with a blank line added to the billing requirements.
- In a repo that already has a `CODING_STANDARDS.md`, `/conform` adds no review rules, so `/code-review` has nothing about requirements to apply.
- The review rules flag what `/conform` itself produces: `<path> @ <sha>` sources of deleted docs, and *approved* requirements for untested behaviour.
- The retire step counts a doc section as covered when any requirement carries its Legacy ID, then deletes the doc. In the trial, "every sign-in attempt is recorded" was counted as covered by a requirement that only formats a string.
- Nothing stops an `assert True` test with a convincing name from making a requirement *implemented*.
- The README and the plugin description claim more than is enforced.

## Solution

Each Area owns source paths, recorded in the Area table, and the drift check asks every Area a commit touches to answer for itself (ADR 0004). The review rules stop flagging `/conform`'s own output and reach repos that already have coding standards. The retire step and drafting judge what a requirement or test actually says. The README and description state what is enforced: Claude's commits, checked and reviewed. The drift check stays a reminder, not a gate (ADR 0003).

## User Stories

1. As a developer, I want a commit that changes an Area's source to need that Area's requirements or a trailer, so that an unrelated edit can't answer for it.
2. As a developer, I want a commit that touches several Areas to need an answer from each, so that one Area's edit doesn't hide another's drift.
3. As a developer, I want a trailer that names an Area, such as `Requirements: unchanged (aut) — reason`, so that I can say one Area didn't change while updating another.
4. As a developer, I want a trailer that names no Area to cover every Area, so that existing commit habits still work.
5. As a developer, I want a `restored` trailer to answer only for the Area of the requirement it names, so that a fix in one Area doesn't excuse another.
6. As a developer, I want a commit that removes the last file an Area path matches to be denied until the table is updated, so that a moved or deleted folder can't leave ownership stale.
7. As a developer, I want a commit that moves a file out of an Area to an unclaimed path to be denied until the table is updated, so that moved code keeps its owner.
8. As a developer, I want a commit judged by the table as last committed for existing files, so that a commit can't remap files to dodge the check.
9. As a developer, I want a new path's ownership read from the commit's own table, so that a move and its table update land together.
10. As a developer, I want a new source file that no Area claims to be answered by any area file, so that scaffolding and ordinary new files aren't blocked.
11. As a reviewer, I want new unclaimed source files flagged, so that they don't pile up unnoticed.
12. As a developer, I want a new Area's paths added by the commit that first lands its code, so that nobody has to guess paths when writing a Spec.
13. As a developer in a repo already conformed, I want the upgrade to propose each Area's paths for my approval, so that ownership starts from paths I agree with, even when the progress file is gone.
14. As a developer in a repo not yet upgraded or with paths not yet approved, I want the drift check to behave as before, so that an upgrade never starts blocking commits by itself.
15. As a developer, I want `/conform` to record the approved Area paths in the table on first install, so that ownership is on from the start for reviewed Areas.
16. As a developer with my own `CODING_STANDARDS.md`, I want `/conform` to show me the requirements review section and ask before appending it, on install and on upgrade, so that the review backstop isn't silently missing.
17. As a developer who declines that section, I want drafting to still check requirements against the plugin's text of it, so that drafts keep their quality checks.
18. As a reviewer, I want a `<path> @ <sha>` source that `git show` can read to pass, so that retired docs don't produce findings.
19. As a reviewer, I want a Requirement ID demanded only in the names of tests added in the range, so that existing tests keep their names.
20. As a reviewer, I want an *approved* requirement flagged as unimplemented only when its code also lands in the range, so that `/conform`'s untested requirements aren't findings.
21. As a developer retiring legacy docs, I want a section counted as covered only when its requirements state what it says, so that deleting the doc loses no intent.
22. As a developer retiring legacy docs, I want to see each section-to-requirement match, so that I can move a wrong one back to uncovered.
23. As a developer conforming a repo, I want a test counted as coverage only when its body asserts the behaviour, so that a name alone can't make a requirement *implemented*.
24. As a developer conforming a repo, I want tests that assert nothing about their apparent behaviour listed for me, so that I can fix them.
25. As a developer, I want a defined way to add a second `Source:` to a requirement, so that appending one doesn't rest on each agent's guess.
26. As a developer fixing a bug with no ticket, I want a defined `Source:` value, so that the requirement can name where it came from without inventing a ticket.
27. As a developer, I want the ADR pass to treat the progress file consistently with the install commit, so that `/conform` leaves a clean tree.
28. As a developer whose repo has no triage-labels doc, I want `/conform` to file issues with the default labels, so that it doesn't depend on a file its setup check never required.
29. As someone deciding whether to adopt the plugin, I want the README and description to say what is checked and whose commits, so that I'm not promised more than I get.

## Implementation Decisions

**Area table**

- The installed requirements README's Area table gains a column for the Area's source paths: gitignore-style patterns anchored at the repo root, several separated by commas. The column is the only lasting record of ownership.
- No source path has two owners. A retired Area's paths are removed. Pending Areas stay exempt through `.drift-ignore`, as now.
- The upgrade step, which today leaves the table untouched, adds the column and fills it only with paths the user approves.
- The trace check also reads this table; its behaviour doesn't change.

**Drift check**

- A source file belongs to the Area whose pattern matches it. A commit is answered per Area: by a change to that Area's file, by a trailer naming the Area, by a `restored` trailer whose requirement is in that Area, or by a trailer that names no Area.
- Unclaimed source files are answered by any area file or trailer, as today.
- Exempt files (the defaults and `.drift-ignore`) are exempt whatever Area claims them.
- A commit is denied when it removes the last file an Area path matches, or renames a file from an owned path to an unclaimed one, without the matching table update. No trailer overrides this. A pattern that matched nothing before the commit is not a finding.
- Ownership of existing files is read from the table at `HEAD`; only paths `HEAD` doesn't have are read from the staged table. This follows the hook's fails-closed rule that a commit can't loosen its own check.
- A table with no paths column, or an Area with no paths, behaves as today.
- A merge resolution is held to the same ownership rules, for what the resolution wrote.

**Installed rules and review section**

- The installed `CLAUDE.md` rules say when the paths column changes: first code for a new Area, and any move or removal.
- Review rules: accept a `<path> @ <sha>` source that `git show` can read; require a Requirement ID in a test name only for tests added in the range, whatever the `Source:`; flag an unimplemented *approved* requirement only when its code lands in the range; flag a new source file that no Area claims.
- A second source is appended to the same `Source:` line, separated by `; `. A bug fix with no ticket writes `fix: <one-line description>`, which the path-exists review rule skips.
- The format version goes up, so conformed repos pick the changes up.

**`/conform`**

- Install and upgrade: when `CODING_STANDARDS.md` exists without a `## Requirements` section, show the text and append it only on a yes. Drafting's check falls back to the plugin's copy when the repo has none.
- Retire: a section is covered when the requirements it maps to state what it says. A shared Legacy ID finds candidates but doesn't settle it. Matches are shown, and a shortfall is treated as uncovered.
- Drafting: read each candidate test's body; only an assertion of the behaviour counts as coverage. The rest are listed for review.
- The ADR pass commits the progress file when git tracks it, as the other commits do.
- Filing issues uses the default label strings when the triage-labels doc is absent.

**Wording**

- The README's opening and the plugin description say Claude's commits are checked and reviewed, and no longer say the Requirements *always* match. No CI check is added.

## Testing Decisions

A good test here gives a seam its real input and checks what comes out: an allow or deny and its full message, or the repo's state after a run. No new seam is needed.

- **Drift check hook**, commit command in, decision out: ownership, per-Area trailers, `restored`, unclaimed files, both stale-path denials, `HEAD` versus staged table, a table with no paths, merge resolutions. Automated, in the existing drift check suite.
- **Installed text**: the new column, review rules, format version and the links to the templates. Automated, in the existing templates suite, with a frozen copy of the current version's text for upgrade trials.
- **`/conform`**: appending the review section, retire coverage, hollow tests, proposing paths on upgrade. Trial scripts and their checkers, run by an agent. The trial fixture needs an existing `CODING_STANDARDS.md`, a section its requirement only partly states, and a hollow test with a convincing name.
- **Review rules**: a seeded range reviewed with `/code-review` through the conventions trial, including cases that must *not* be flagged.

The last two are trials, so wording in `/conform` and the review rules can regress without a suite failing.

## Out of Scope

- A CI check, or checking commits made by people.
- Verifying that an `unchanged` or `restored` trailer is true; review remains the backstop.
- Denying new source files that no Area claims.
- Catching a file that is moved and heavily rewritten in one commit (ADR 0004).
- Changes to the Ticket board.
- The trial's other minor points: plain path mentions treated as links, line endings when copying templates, and when review is mandatory.

## Further Notes

- ADR 0004 and the `Area` glossary entry were written during the design session and are not yet committed. Commit them before tickets are worked.
- The trial that found the retire, hollow-test and small-fix gaps used a small scratch repo and reviewed by hand, not with `/code-review`.
