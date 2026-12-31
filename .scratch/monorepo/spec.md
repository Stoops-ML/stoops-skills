Status: ready-for-agent

# Monorepo support

## Problem Statement

A monorepo keeps work beside the part it belongs to: a subfolder has its own `.scratch/`, its own ADRs and its own glossary. The workflow only knows the repo root.

- The Ticket board reads the root's `.scratch/` alone, so a subfolder's tickets don't appear at all.
- A blocker written as a path to a ticket in another folder is misread: every run of digits in the path, including digits in the file's slug, is taken as a ticket number in the same Feature.
- There is one folder of Requirements for the whole repo, so a part's Requirements don't live with its code, ADRs and tickets.
- A source file that no Area claims is satisfied by an edit to any Area's file, however unrelated.
- The drift check and trace check skip the root's `.scratch/` and `docs/` only, so a user adds an ignore entry by hand for every subfolder.
- `/conform` looks at the root's ADRs only and has no notion of the repo's parts.

## Solution

A subfolder with its own `.scratch/` or Requirements is a **Component**. Each Component keeps its own Requirements, ADRs, tickets and stories; the root keeps what no single Component owns. There is still one install per repo, one format version, one drift check and one trace check, and Area codes and Requirement IDs are unique across the whole repo.

The Ticket board finds every `.scratch/` by itself and shows the whole repo, grouped by Component. `/conform` proposes the Components, installs them in one commit, and can move an existing root-only install into them without changing any Requirement ID.

## User Stories

### Components

1. As a developer of a monorepo, I want each subfolder with its own `.scratch/` or Requirements treated as a Component, so that the workflow follows the way my repo is laid out.
2. As a developer, I want a Component to be able to sit inside another, with each file and ticket belonging to the nearest one above it, so that grouping folders don't get in the way.
3. As a developer of a repo with no subfolders of this kind, I want everything to look and behave as for a single-part repo, so that monorepo support costs me nothing.

### Ticket board

4. As a developer, I want the board to find every `.scratch/` in the repo with nothing to configure, so that a new Component shows up as soon as it has a ticket.
5. As a developer, I want the board to skip ignored folders, installed dependencies, nested repos and worktrees, so that copies of my tickets never appear twice.
6. As a developer, I want a Component's Feature shown as `<component>/<feature>` and a root Feature by its bare name, so that two Features with the same name stay apart.
7. As a developer, I want the board grouped by Component, so that I can see what is left in each part.
8. As a developer, I want to name a Component to see all its Features, so that I can narrow the board to one part.
9. As a developer, I want to name `<component>/<feature>` to see one Feature, so that I can narrow further.
10. As a developer, I want a bare Feature name to show every Feature with that name, so that I don't have to remember where each lives.
11. As a developer who names something unknown, I want the known Components and Features listed, so that I can correct it.
12. As a developer working inside a Component, I want the board to show the whole repo, so that I see blockers that sit elsewhere.
13. As a developer, I want one HTML page at the repo root's `.scratch/`, wherever I ran the board from, so that there is a single page to keep open.
14. As a developer, I want the page to group, filter, search and link by Component as well as Feature, so that same-named Features never share an address.
15. As a developer, I want each Feature's Up next command to name the ticket or map by its path from the repo root, so that the command works as copied.
16. As a developer, I want an open page rewritten when a ticket, Spec or map changes in any Component, at any depth, so that it never shows a stale Component.
17. As a developer, I want the board to stay quick with many Components, so that adding parts doesn't make it slow to run or refresh.

### Blockers

18. As a developer, I want a ticket blocked by another Feature's ticket written as that ticket's path from the repo root, so that the line reads the same from any folder.
19. As a developer, I want a bare number on a `Blocked by:` line to keep meaning a ticket in the same Feature, so that the common case stays short.
20. As a developer, I want a ticket blocked by a path to stay blocked until that ticket is resolved or wontfix, so that nothing is offered before its blocker lands.
21. As a developer, I want the board to show which Component, Feature and number a cross-Feature blocker is, so that I can find it.
22. As a developer, I want digits inside a path never read as ticket numbers, so that a slug with a number in it blocks nothing by accident.
23. As a developer, I want a blocker that points to no ticket, by path or number, to keep its ticket blocked and be marked broken, so that a typo or rename can't quietly free work.
24. As a developer, I want the installed instructions to tell `/to-tickets` this one written form, so that new tickets are readable by the board.

### Requirements

25. As a developer, I want each Component to keep its own area files under its own `docs/requirements/`, so that Requirements travel with the code.
26. As a developer, I want the root to keep Areas for behaviour no single Component owns and for code outside every Component, so that nothing is without a home.
27. As a developer, I want behaviour that spans Components written in the Component that carries it out, and at the root only when two or more do so jointly, so that there is a clear rule for where it goes.
28. As a developer, I want only the root README to hold the format, conventions and version marker, so that there is one copy to upgrade.
29. As a developer, I want a Component's README to hold just its Area table, so that it is short and can't drift from the format.
30. As a developer, I want `Paths`, test paths, `Source:` paths and ignore patterns written relative to the Component, so that moving or renaming a Component breaks nothing inside it.
31. As a developer, I want an Area unable to claim files outside its Component, so that ownership is visible from where the Area lives.
32. As a developer, I want Area codes and Requirement IDs unique across the repo, so that a test, trailer or ticket can cite one without saying where it lives.
33. As a developer, I want a duplicate Area code or Requirement ID in two Components reported, so that two parts can't silently share one.

### Drift check and trace check

34. As a developer, I want a commit to answer for every Area it touches, whichever Component declares it, so that the check behaves the same across the repo.
35. As a developer, I want a changed source file that no Area claims to need an area file of its own Component, so that an edit elsewhere can't vouch for it.
36. As a developer, I want an unclaimed file outside every Component to need a root area file, so that the same rule holds at the root.
37. As a developer, I want `.scratch/` at any depth and each conformed Component's `docs/` exempt automatically, so that I don't write ignore entries for them.
38. As a developer, I want a `docs/` folder that is not a Component's, such as one inside source, still checked, so that real code isn't exempted by its folder name.
39. As a developer, I want each Component's ignore patterns read from the last commit, so that a commit can't exempt its own files.
40. As a developer, I want a removed or moved path that leaves a Component's `Paths` stale denied, so that tables stay true.
41. As a developer, I want the trace check to resolve test paths from the Component that declares them, so that relative paths are checked.
42. As a developer, I want a broken Component table or area file to block the commit with the reason, so that an unreadable Component never reads as "allow".
43. As a developer, I want the checks to run from any folder of the repo with the same answer, so that where I commit from doesn't matter.

### Filing work

44. As a developer, I want a Feature confined to one Component to keep its Spec, tickets and stories in that Component, so that its history lives with it.
45. As a developer, I want a cross-Component Feature kept at the root, so that it isn't hidden in one part.
46. As a developer, I want the installed instructions to state where work is filed, so that skills follow it without `/conform` editing Matt's tracker docs.

### Conform

47. As a `/conform` user, I want it to propose Components from workspace manifests, subfolder manifests and existing `.scratch/` folders, so that I don't list them from nothing.
48. As a `/conform` user, I want to edit and approve the Component list before anything is written, so that the layout is mine.
49. As a `/conform` user, I want Areas proposed within each Component, plus root Areas for the rest, with every source path covered once, so that ownership is complete.
50. As a `/conform` user, I want one install commit covering every approved Component, so that the drift check switches on for the whole repo at once.
51. As a `/conform` user, I want one progress file at the root, so that I can see where the whole repo stands.
52. As a `/conform` user, I want each Area's gap and bug tickets filed in its Component's `.scratch/conform/`, so that they sit with the code they concern.
53. As a `/conform` user, I want the ADR pass to cover every Component's ADRs, each with its own numbering, so that all decisions are tidied.
54. As a `/conform` user, I want drafting an Area to read the ADRs of its Component and the root, so that rationales link to the right decisions.
55. As a `/conform` user, I want legacy requirements docs found and retired in any Component, with what is kept written in the right Component, so that retiring works across the repo.
56. As a `/conform` user, I want a re-run to offer new Components, so that the repo can grow.
57. As a `/conform` user with a root-only install, I want a re-run to offer to move each Area into the Component its paths are in, keeping all Requirement IDs, so that I don't start again.
58. As a `/conform` user, I want an Area spanning two Components shown for me to split or leave at the root, so that nothing is moved by guesswork.
59. As a `/conform` user, I want the move to rewrite paths to their Component-relative form and leave the trace check clean, so that nothing breaks.
60. As a `/conform` user of a repo with no source, I want the install to work as today, so that new repos are unaffected.

## Implementation Decisions

**The Component**

- A Component is a subfolder of the repo that has its own `.scratch/` or its own `docs/requirements/`. The root is not a Component. Components may nest; the nearest one owns.
- Components are found from the repo's files; no list of them is recorded. Ignored folders, installed dependencies, nested repos and worktrees are not searched.
- A Component is *conformed* when it has a requirements README. Requirements ownership and the `docs/` exemption go by the nearest conformed Component.

**Layout and format**

- One install per git repo. The root requirements README switches the workflow on, and alone holds the format, the conventions and the version marker. It exists in every adopted repo, even with an empty Area table.
- A Component's requirements README holds its Area table only. It has its own drift ignore file.
- Every path written in a Component's README, area files and drift ignore file is relative to that Component.
- Area codes and Requirement IDs are unique across the repo.
- The format version goes up, and the installed instructions and coding-standards text are updated to match.

**Blockers**

- A `Blocked by:` entry is either a bare number, meaning a ticket in the same Feature, or a ticket file's path from the repo root. No other path form is read.
- An entry that resolves to no ticket is *broken*: the ticket is blocked, is not the frontier, and the entry is shown as broken.
- The rule stays in the shared ticket library, so every user of it agrees.

**Ticket board**

- A Feature is identified by its Component and name, shown as `<component>/<feature>`, or the bare name at the root. The page's data and addresses use the same identity.
- The feature argument accepts a Component, a `<component>/<feature>`, or a bare Feature name.
- The board and the refresh hook work from the repo root, wherever they are run, and write one page there.
- Process starts must not grow with the number of Components, within the existing bounds of the performance suite.

**Checks**

- Every check reads all Area tables through the one reader that `requirements-reader` introduces, and treats them as one set.
- An unclaimed source file is satisfied only by an area file of its nearest conformed Component, or a root one when it is in none.
- `.scratch/` at any depth and each conformed Component's `docs/` are exempt from the drift check and are not read for Citations.
- The drift check keeps failing closed: a Component table, area file or ignore file that can't be read denies the commit.

**Conform**

- It proposes Components, then Areas within them and at the root, and writes nothing before approval.
- The install stays one commit. The progress file stays at the root. Gap, bug and verification tickets go in the Component's own conform Feature.
- The ADR pass, drafting, and the retire step work across the root and every Component.
- A re-run offers new Components, and offers to move a root-only install into Components.

**Domain docs**

- The glossary gains **Component**, and the entries for Requirements, Area, Stories file, Feature and Ticket board are brought in line.
- An ADR records that Requirements live per Component with one install per repo, against a single root folder.

## Testing Decisions

A good test drives a command line or hook input on a scratch repo and asserts on what comes out: printed lines, page data, exit code, findings or the full deny message. No test sources a script to call its internals. No new seams are added.

| Behaviour | Seam | Prior art |
|---|---|---|
| Finding Components, Feature names, blockers | the board script's command line: printed board and page data | the Ticket board suite |
| Speed with many Components | process count and time bounds | the ticket performance suite |
| Grouping, filtering and links on the page | the browser check, run by hand | the page check |
| Page rewrite on a Component's change | the refresh hook | the board refresh suite |
| Several Area tables, unclaimed files, exemptions | the drift check's hook JSON in, allow or deny out | the drift check suite |
| Component-relative paths, unique codes and IDs | the trace check and requirements check command lines | their suites |
| Installed text and format version | the templates suite | existing template cases |
| `/conform` on a monorepo, including the move | trial scripts on a scratch monorepo, run by hand | the conform trial scripts |

`/conform` is a prompt, so the trial is its only check.

Cases that must be covered beyond the obvious: a slug containing digits in a blocker path; the same Feature name in two Components; a nested Component; a nested repo and a worktree holding copies of tickets; a Component with `.scratch/` but no Requirements; a commit that touches two Components; a `docs/` folder inside source; and a repo with no Components, whose output must not change.

## Out of Scope

- A separate install per Component, or conforming one Component on its own.
- Monorepos made of several git repos or submodules.
- Per-Component format versions, conventions or coding standards files.
- Editing Matt's setup docs.
- Matt's skills' own behaviour in choosing a `.scratch/`; the installed instructions state the rule.
- Moving existing tickets, Specs or ADRs between the root and Components.
- Rewriting existing `Blocked by:` lines written in other forms; they show as broken until edited.

## Further Notes

- **Order.** The `requirements-reader` feature, which puts the reading of Area tables in one place, has landed, so nothing outside this Spec holds up its work.
- **Breaking changes are acceptable.** No compatibility with older blocker forms or format versions is owed beyond the re-run's upgrade and move.
- **One point not discussed during design:** a Component with a `.scratch/` but no Requirements is treated, for ownership, as part of the nearest conformed Component above it, or the root.
- This repo has no Requirements files, so there is no requirements-first step to carry out, and no stories file is written.
