Status: ready-for-agent

# One reader for Areas and requirements

## Problem Statement

The drift check, the trace check and the requirements check each read the requirements files their own way. The Area table is parsed twice, and "is this requirement live?" is answered by two rules that disagree:

- The trace check treats a requirement as retired when its heading is struck through or its status says `retired`.
- The drift check only looks for an unstruck heading. So a `Requirements: restored — req-xxx-nnn` trailer naming a requirement with a plain heading and `Status: retired` is accepted, and the commit goes through with a trailer that vouches for nothing.

The two also differ on where a requirement may live (any area file, or the one the Area table gives for its code) and on how many digits a Requirement ID's number may have. A developer can't predict which answer a commit will get, and every change to the requirements format has to be made in several places.

## Solution

One requirements reader is the only thing that parses the Area table and the area files. The drift check, the trace check and the requirements check ask it, so they give the same answers. The `restored` bug is fixed first, on its own, so it ships without waiting for the refactor.

## User Stories

1. As a developer, I want a `restored` trailer naming a requirement retired by its status denied, so that a fix is only vouched for by a requirement that is still active.
2. As a developer, I want a requirement to be retired when its heading is struck through or its status says so, so that every check agrees on it.
3. As a developer, I want a `proposed`, `approved` or `implemented` requirement to still count as active, so that `restored` trailers that pass today keep passing.
4. As a developer, I want a `restored` ID to be accepted only when it is in the area file the Area table gives for its code, so that the drift check and the trace check agree on whether it exists.
5. As a developer, I want a commit denied when that area file can't be parsed, with the parse error in the message, so that I know what to fix.
6. As a developer finishing a merge, I want the other parent tried before the commit is denied, so that a requirement readable there still answers.
7. As a developer, I want a `restored` trailer unable to name a requirement or Area that the same commit adds, so that a commit can't vouch for itself.
8. As a developer whose Area has passed 999 requirements, I want the trailer to accept the ID, so that its width doesn't matter.
9. As a developer, I want every other commit allowed or denied exactly as before, with the same messages, so that the refactor changes nothing I didn't ask for.
10. As a developer, I want the check to start no more processes on the commit path than it does now for commits without a `restored` trailer, so that commits don't get slower.
11. As a `/conform` user, I want the requirements check and the trace check to print and exit as before, so that the skill's Check steps still work.
12. As a developer, I want a missing or cut-short reader to block the commit, so that a broken plugin install never reads as "allow".
13. As a plugin maintainer, I want the requirements format parsed in one place, so that a format change is made once.
14. As a plugin maintainer, I want the suites that cover the reader to run when it changes, so that a selective test run doesn't skip them.

## Implementation Decisions

- **Order.** The `restored` retired-status fix lands first, with a regression case, as its own change. The reader follows.
- **The reader** is a Perl module that runs inside its callers' processes. It owns the file format only: the Area table (code, area file, paths) and each requirement (ID, heading, retired or not, status, Statement, raw Verification value).
- **Verification entries** are still split into `test:` path and name pairs by the trace check, its only reader.
- **The requirements check** keeps its command line, modes, output and exit codes, and becomes a thin command line over the reader.
- **The drift check** loads the reader the way it loads its other Perl programs, keeping the guard that blocks the commit when a program file is missing, unreadable or cut short.
- **The trace check** uses the reader in its own process. It no longer copies blobs to disk or starts another shell only to have them parsed.
- **The separate Area table program and the drift check's own heading search are removed.**
- **`restored` lookup.** The ID must head an active requirement in the area file that the Area table of the same tree gives for its code. The trees are the ones tried today (`HEAD`, then the other parents when finishing a merge, and the staged files during a merge). A tree whose area file can't be parsed doesn't hold the ID; if no tree does and one failed to parse, the deny message gives that parse error.
- **Trailer ID shape.** The number in a `restored` ID may have any number of digits, as everywhere else.
- **Glossary.** "Requirement status" now says when a requirement is retired and that any other is active.

## Testing Decisions

- A good test drives a command line and asserts on what comes out: the exit code, the findings, and the full deny message. No test loads the reader directly.
- The reader has no suite of its own. It is tested through the requirements check, the trace check and the drift check at their existing seams.
- The existing suites passing unchanged is the evidence that behaviour didn't move. The only new or changed expectations are for the accepted behaviour changes: retired by status, the Area table's file, the parse error on `restored`, and a number that isn't three digits.
- The drift check suite's cases for a missing or cut-short program file cover the reader too.
- A refactor's regression check also names at least one input the suites don't cover (see the workflow doc), such as an Area table with a malformed row.
- Prior art: the drift check suite's `restored` and `shall` cases, and the requirements check and trace check suites.

## Out of Scope

- One answer to "is this path source, and which Area owns it?", shared with `/conform`. It is a later candidate that builds on this reader.
- The ticket reader reading a fenced `Status:` line as the ticket's status.
- Restructuring how the drift check works out a commit's bases.
- Any change to the requirements format, the installed templates or the format version.

## Further Notes

- This repo has no Requirements files, so there is no requirements-first step to carry out.
- The drift check's fail-closed and "one test seam" coding standards apply.
- A repo with a missing or wrong Area table row will now have a `restored` commit denied where it passed before. This was accepted.
