Status: ready-for-agent

# Code citations: source code cites the Requirement ID it satisfies

## Problem Statement

A requirement's **Trace** runs to its tests: the Verification names a test, and the test cites the Requirement ID. Nothing links a requirement to the code that implements it. To find the implementation of `req-aut-003`, a reader has to open its test and work backwards. Nothing says whether the code was written for a requirement or by accident.

## Solution

When code is written or changed for a requirement, it carries a **Citation** (glossary): the bare Requirement ID in a comment on the function or block that satisfies it. Searching for `req-aut-003` then finds the requirement, its test and its implementation. The trace check reports a stale Citation (an ID that doesn't resolve to a live requirement), so the comments can't quietly rot.

## User Stories

1. As a developer reading code, I want a comment naming the requirement a block satisfies, so that I can find the requirement without searching the tests.
2. As a developer looking at a requirement, I want to search for its ID and land on the code that implements it.
3. As a reviewer, I want a retirement commit to remove the Citations with the code and tests, so that no comment points at a retired requirement.
4. As a developer, I want a commit that cites a mistyped or retired ID to be flagged, so that every Citation leads to a live requirement.
5. As a developer in a repo that was conformed before this rule, I want old code left alone, so that adopting the rule doesn't mean a sweep.

## Implementation Decisions

- **Rule**: item 4 of `templates/claude-md-section.md` gains the Citation rule. Code written or changed to satisfy a requirement carries a Citation, bug fixes included (they write their requirement in as *approved*). A commit that ends with `Requirements: unchanged — <reason>` needs none. The Citation is the bare `req-xxx-nnn` token in the language's own comment syntax, with no prefix and no paraphrase of the statement (the area file is the one place the wording lives). It sits on the function or block that satisfies the requirement, not on every line; one block may cite several IDs.
- **Lifecycle**: a retirement commit removes every Citation of the ID along with the code and the tests. A commit that changes a requirement's statement greps its ID and updates each cited block in the same commit.
- **No backfill**: existing code gains Citations when it is next changed for a requirement. `/conform` adds none.
- **Glossary**: new term **Citation**, already in `GLOSSARY.md`. **Trace** keeps its meaning (requirement to test); a Citation is not part of a Trace.
- **Check**: `lib/trace-check.sh` gains direction 4 (source → requirement). Every `req-xxx-nnn` in a source file must name a live requirement. Findings reuse `undefined` and `retired`, with the source file as `<file>`. Source files are tracked files that are not test files (direction 3's set), not under `docs/`, and not matched by `.drift-ignore`. Legacy IDs are not checked. There is no check that an `implemented` requirement is cited somewhere.
- **Format**: `templates/requirements-readme.md` moves to v7 and `tests/fixtures/` gets a frozen v6 copy, so `/conform`'s rerun upgrades existing repos. The plugin version moves to 0.7.0 in its own commit.
- **No ADR**: easy to reverse, and the alternative of widening **Trace** was a naming choice, not a trade-off with a cost.

## Out of scope

- Backfilling Citations into existing code.
- Checking that every `implemented` requirement is cited.
- Requiring a Citation on any particular kind of code mechanically.
- Widening the drift check's triggers: a commit staging only source files isn't trace-checked (see ticket 02 notes).
