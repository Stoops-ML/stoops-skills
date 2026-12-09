Status: ready-for-agent

# Trace check: fail when a requirement's test or a test's Requirement ID doesn't resolve

GitHub issue: https://github.com/Stoops-ML/stoops-skills/issues/8

## Problem Statement

A requirement's `Verification: test: <path> "<name>"` is checked only when someone runs that test or `/code-review` reads it (ADR 0001). Nothing fails mechanically when:

- the named test file or test is renamed or deleted, so the requirement points at nothing;
- a test cites a Requirement ID that no area file defines (a typo) or that is retired;
- an `implemented` requirement has `test: TBD`, or no test at all.

The drift check catches source changes without a requirements change, but not this drift between the area files and the tests. Repos moving to stoops-skills from a tool that enforces a two-way trace lose that guarantee.

## Solution

A **trace check** (glossary: **Trace**) that reports every broken trace, in both directions, by reading references only. It never runs tests, so nothing about pass/fail is stored (ADR 0001). The drift check denies a commit that introduces a broken trace, `/conform`'s Check runs it on the draft, and `/whats-next` surfaces traces that were already broken.

## User Stories

1. As a developer, I want a commit that renames or deletes a test named in a Verification denied, so that the requirement never points at nothing.
2. As a developer, I want a commit whose test cites a mistyped or retired Requirement ID denied, so that every citation leads to a live requirement.
3. As a developer, I want a commit that marks a requirement `implemented` with `test: TBD` denied, so that `implemented` always comes with a test (or a non-test method).
4. As a developer in a repo that already has broken traces, I want commits that don't add new ones to go through, so that old breakage doesn't block unrelated work.
5. As a developer, I want `/whats-next` to tell me how many traces are broken, so that old breakage gets noticed without derailing my current ticket.
6. As a reviewer of a `/conform` draft, I want mistyped test names in Verifications caught before the draft is shown to me.
7. As a plugin maintainer, I want the hook, `/conform` and `/whats-next` to share one implementation, so that they can never disagree.

## Implementation Decisions

- **Script**: `lib/trace-check.sh`, beside `lib/req-check.sh`. Runtime limits are the drift check's (bash, git, coreutils, perl). It reuses `lib/req-check.sh`'s requirement-heading rules rather than copying them, and the drift check's default test-file patterns from one shared place. Output: one line per finding, `<file>: <req-id>: <reason>`, where `<file>` is the area file for directions 1 and 2 and the test file for direction 3. Exit 1 when there is any finding, 0 when none, 2 on an error.
- **Direction 1 (Verification → test)**: every requirement that is not retired and has a `test:` Verification other than `TBD`, whatever its status. `<path>` is relative to the repo root and must be a tracked file. `<name>` is everything between the first `"` after the path and the last `"` on the line, and must occur in that file as an exact substring. No per-language parsing: a name that appears only in a comment counts as resolved. A Verification line of the wrong shape is a finding (`cannot parse Verification`), not an error.
- **Direction 2 (implemented → test)**: an `implemented` requirement whose Verification is `test: TBD`, missing, or has an unparseable method is a finding. `inspection`, `analysis` and `demonstration` are skipped. Retired requirements are skipped in directions 1 and 2.
- **Direction 3 (test → requirement)**: every `req-xxx-nnn` in a test file must name a live requirement. Findings: `undefined` (area code not in the README's Areas table, or number not in that area's file) and `retired`. Test files are tracked files matching the drift check's default test patterns (`test/`, `tests/`, `__tests__/`, `*.test.*`, `*_test.*`, `test_*.*`, …) plus every file a `test:` Verification names. `.drift-ignore` does not widen the set. Legacy IDs are not checked, and neither are docs, ADRs, stories or tickets. No new marker, decorator or comment convention: the citation is the Requirement ID, normally in the test name, as `/code-review` already asks.
- **Hook**: in `hooks/drift-check.sh`, on a commit that stages an area file or a test file, run the trace check against the `HEAD` tree and against the index, and deny only findings present in the index but not at `HEAD`. A rename of a test that breaks an untouched area file's trace is therefore caught. There is no override trailer: a broken trace is fixed in the same commit. Fails closed under `CODING_STANDARDS.md`: an error denies.
- **`/conform` Check**: `draft-area.md` runs the trace check on the draft. An Area isn't marked reviewed while it has broken traces.
- **`/whats-next`**: `facts.sh` gains `broken_traces=<n>|none`. The skill mentions a non-zero count as a note beside its recommendation; it becomes the recommended step only when nothing is claimed and the frontier is empty.
- **Requirements README**: one line under the Verification bullet: "The trace check (`lib/trace-check.sh`) fails when a `test:` pass criterion or a Requirement ID cited in a test doesn't resolve." The format marker goes to v6 so `/conform`'s rerun upgrades existing repos.
- **Review template**: `coding-standards-requirements.md` keeps its rule flagging an `implemented` `test` requirement when no test name contains its Requirement ID. That is the judgement the mechanical check leaves out (cite your requirement in new tests).
- **No ADR**: comparing against `HEAD` follows the one-"shall" check's precedent and is easy to reverse.

## Out of scope

- Running the check in CI.
- Running tests or recording pass/fail.
- A `Tier` attribute checked against a test marker (its own issue once a repo has a `Tier` convention).
- Checking Legacy IDs, or Requirement IDs cited outside test files.
- Per-language test discovery.
