# 03: Requirements file format

Type: grilling
Status: resolved
Blocked by: 08

## Question

What does a `docs/requirements/<area>.md` file look like, following the lightweight requirements-engineering subset that "Requirements engineering practice" (08) recommends?

- What sections does the file have, and how is a single requirement laid out: EARS-style statement, Requirement ID, rationale, verification method, status, and any Legacy ID?
- Which EARS patterns are allowed, and how strictly are they enforced?
- How are the optional attributes (priority, source, stakeholder, FR/NFR typing) switched on for a repo, and where are they shown?
- Does the requirement type belong in the Requirement ID (e.g. `req-aut-fr-003`), or does `req-xxx-nnn` stand?
- How are the statuses (proposed → approved → implemented → verified → retired) recorded, and how does a retired requirement look?
- From ticket 08: should the verification field carry a pass criterion (e.g. `test: <file> "<case>"`)?
- From ticket 08: should trace-to-source (the Spec or issue that introduced a requirement) be on by default instead of optional, as all the sources treat it as essential?
- From ticket 08: should lifecycle status and verification status be separate attributes (INCOSE), so a verified requirement whose test later fails has somewhere to go? This would revisit the single status list settled in charting.
- From ticket 08: EARS was designed mainly for high-level stakeholder requirements. Does it still fit per-area system behaviour, or is it a recommended style rather than a rule?
- How are three-letter area codes chosen and recorded in `docs/requirements/README.md`, and how is a clash between two areas avoided?

## Answer

Settled by grilling (2026-12-01).

**Requirement status** has four lifecycle states: proposed → approved → implemented → retired. This replaces the five-state list from charting. Verification is not a status: a requirement is verified when its pass criterion is checked (the test suite runs, or `/code-review` inspects it), and the result is never written back to the file. A stored "verified" or "passed" value would itself drift, so it is removed rather than managed. Glossary updated: **Requirement status**, **Pass criterion**. Recorded as [ADR 0001](../../../docs/adr/0001-verification-is-derived-not-stored.md).

**Statement.** "shall" is mandatory, one requirement per statement (no compound "shall … and shall"), in glossary terms. The five EARS patterns (ubiquitous, event-driven, state-driven, unwanted behaviour, optional feature) are the recommended style, not a rule. `/code-review` flags a missing "shall" or a compound statement but not a non-EARS sentence. No linter.

**Requirement ID** stays `req-xxx-nnn`. The type is never in the ID, because reclassifying a requirement would change its ID.

**One requirement:**

```markdown
### req-aut-003: Lock after repeated failures

When a user fails sign-in 5 times within 15 minutes, the system shall lock the account for 30 minutes.

- Status: implemented
- Rationale: Slows password guessing without permanent lockouts that need support.
- Verification: test: tests/auth.test.ts "req-aut-003 locks after 5 failures"
- Source: .scratch/login-hardening/spec.md
- Legacy ID: AUTH-12
```

Attributes always appear in this order: Status, Rationale, Verification, Source, Legacy ID (only when one exists), then any optional attributes the repo has turned on.

- **Rationale**: required in every status, one or two sentences. `/code-review` flags it when it's missing or only repeats the statement. Conform writes `Rationale: unknown (derived from code)` and leaves the requirement *proposed*. It can't reach *approved* until someone writes the real reason or confirms the behaviour is arbitrary ("historical; no known constraint").
- **Verification**: a method (`test`, `inspection`, `analysis`, `demonstration`) plus a pass criterion. For `test`, the criterion is the file and the case name, and the case name contains the Requirement ID. A *proposed* or *approved* requirement may give the method with `TBD` as the criterion. It must be filled in before *implemented*.
- **Source**: required (trace to source is on by default). It's an append-only list of the Specs or issues that introduced or changed the requirement, so it also serves as a short change history. Conform writes `conform (derived from code)` or names the doc it drew on.

**Area file**: a header (area name, code, one-paragraph scope), then `## Requirements`, a flat list in ID order. There are no sub-sections by status or type, which would mean noisy moves in diffs. A retired requirement stays in place as `### ~~req-aut-002~~: <title> (retired)` with a `Retired:` attribute giving the reason and the Spec or issue that retired it.

**Spanning areas**: each requirement has one home area, the one whose behaviour it constrains. Other areas may mention it by ID in their scope paragraph but never copy it.

**`docs/requirements/README.md`**:
- An area table (code | area | file | one-line scope) serves as the only registry. Whoever creates an area (conform, or the first Spec that touches it) picks a mnemonic `[a-z]{3}` code that isn't taken in the table. Codes of retired areas stay in the table marked retired and are never reused.
- A `## Conventions` section turns on optional attributes (priority, stakeholder, FR/NFR type), e.g. `Optional attributes: Priority (must/should/could), Type (FR/NFR)`. An attribute that's on is required on every non-retired requirement in the repo.

**Checks across the whole set** (consistent, no duplicates, failure behaviour covered): `/code-review` runs them on every area file the change touches, and conform runs them on each area as it drafts it. The exact check wording belongs to "Drift check rules" (05).
