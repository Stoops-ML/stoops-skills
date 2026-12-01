# 04: How a ticket carries the requirements-first step

Type: grilling
Status: resolved
Blocked by: 01, 03

## Question

How does the requirements-first step pass through the main flow (`/to-spec` → `/to-tickets` → `/implement` or `/implement-spec` → `/code-review`)?

- What does the Spec say about which Requirements it changes, and in what form (new Requirement IDs, edits, retirements)?
- What does each ticket's acceptance criteria say about the Requirements update, and where in the ticket?
- Exactly what goes in our own `CLAUDE.md` section, in `CODING_STANDARDS.md` and in the ticket template (ticket 01 found `docs/agents/*.md` alone won't reach the skills). Does `/to-tickets` follow the requirements-first template from a convention, or does it need a stoops-skills wrapper (settle with a trial run)?
- How does a Requirements update land with its code (same commit, or a commit before it)?
- Which skill moves a requirement through each status: who sets *proposed* (the Spec?), *approved* (the ticket's first step), *implemented* (when the code lands) and *retired*? ("Requirements file format" (03) dropped *verified*: verification is checked against the pass criterion, never stored.)
- Who fills in a `TBD` pass criterion before *implemented*, and who appends the Spec or issue to a requirement's `Source:` list when it changes it?

## Answer

Settled by grilling (2026-12-01).

**Status through the flow.**

| Status | Set by | When |
|---|---|---|
| *proposed* | the Spec (`/to-spec`), or conform | New requirements are written into their area files with real Requirement IDs from the README registry, so IDs are allocated in one place and parallel ticket branches can't collide. |
| *approved* | the ticket's first step | The wording is finalised against the design. Work that doesn't come from a Spec (a `/triage` ticket, a bug fix) writes its requirement directly as *approved*. |
| *implemented* | the ticket, in the commit that lands the code | Any `TBD` pass criterion must be filled in by then. `/code-review` flags *implemented* requirements that still say `TBD`. |
| *retired* | the ticket that removes the behaviour | In the same commit as the code removal: struck-through heading, a `Retired:` line (reason + Spec), and tests carrying that ID deleted. |

Edits and retirements of existing requirements are only described in the Spec. The area file keeps describing current behaviour until the ticket lands them.

**The Spec** gets a `## Requirements changes` section after Implementation Decisions, with three lists:
- **Add**: ID and title of each new *proposed* requirement.
- **Change**: ID, new statement, and why.
- **Retire**: ID and reason.

Every behaviour-changing user story or decision maps to at least one entry, or to "no Requirements change".

**The ticket.** The first acceptance criterion is always the requirements step, in one of two forms:

```
- [ ] Requirements first: req-aut-003 (add: proposed → approved), req-aut-001 (change: new statement per Spec); each set to implemented with its pass criterion filled in, in the commit that lands the code
- [ ] Requirements first: no change — <reason>
```

IDs appear only in this criterion, not in "What to build".

**Commits.** Requirements first is the order of work inside the ticket: update the requirement, then write tests named with its ID, then write the code. The requirement update lands in the **same commit** as the code, so the drift hook checks each commit on its own. If a ticket needs several commits, the first carries the requirement as *approved*, later ones use the `Requirements: unchanged — <reason>` trailer, and the last sets *implemented*.

**Source.** Whoever edits a requirement appends where the change came from: the Spec path if there is a Spec, otherwise the ticket path. A ticket working from a Spec doesn't add its own path.

**Where the rules live.**
- `CLAUDE.md`: a stoops-owned section `## Stoops skills: Requirements`, separate from Matt's setup section, under about 15 lines. Five rules, one per step of the flow: where Requirements live (with a pointer to the format), the Spec rule, the ticket rule, the implementing rule, and the trailer rule.
- `docs/requirements/README.md`: the full file format, next to the area registry and optional attributes.
- `CODING_STANDARDS.md`: a `## Requirements` section for `/code-review`. It is user-owned, never rewritten by setup, and always read by review. It covers reading full commit messages (`git log --format=full`), checking each behaviour change against its requirement or a true `unchanged` reason, and the per-requirement and whole-set checks. The exact content belongs to "Drift check rules" (05). Conform creates the file if it's missing.

**No wrapper skills by default.** The rules reach `/to-spec` and `/implement` through `CLAUDE.md` and the ticket text. Whether `/to-tickets` (or `/to-spec`) follows the convention in practice is settled by "Trial Matt's spec and ticket skills against the convention" (09). A thin wrapper is written only if that trial fails.

**Amended** by "Trial Matt's spec and ticket skills against the convention" (09): the trial passed, so no wrapper skills. The `CLAUDE.md` rules change in three ways: rules 2 and 3 name `/to-spec` and `/to-tickets`; rule 2 requires `test: TBD` (method kept) and one "shall" per requirement; rule 3 drops "IDs appear only in this criterion". The exact wording is in 09's answer.
