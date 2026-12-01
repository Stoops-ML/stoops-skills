# Stoops Skills

A Claude Code plugin that sits on top of mattpocock-skills and adds a spec-driven workflow, where the documented requirements always match the code.

## Language

**Requirements**:
The living description of what one area of the system does now, kept in step with the code.
_Avoid_: living spec, spec (for this meaning)

**Area**:
A part of the system whose behaviour one Requirements file describes, named by a three-letter area code. Each requirement belongs to exactly one area.
_Avoid_: module, component (for this meaning), section

**Conform**:
To bring an existing repo onto the spec-driven workflow by drafting its Requirements from the code as it is now, area by area, for a person to review.
_Avoid_: migrate, onboard, backfill

**Requirement ID**:
The stable identifier of a single requirement, in the form `req-xxx-nnn`, where `xxx` is a three-letter area code and `nnn` a zero-padded number unique within that area.
_Avoid_: spec ID, requirement number

**Legacy ID**:
An identifier a requirement carried before the repo adopted Requirement IDs, kept as an alias so existing references still trace to it.
_Avoid_: old ID, external ID

**Requirement status**:
Where a requirement stands in its lifecycle: proposed, approved, implemented, or retired. A retired requirement stays in place and its Requirement ID is never reused. Whether a requirement is verified is not a status: it is found by checking the requirement's pass criterion, never recorded.
_Avoid_: state, deleted requirement, verified (as a status)

**Requirements-first step**:
The part of a ticket that updates the affected requirements before any tests or code are written, recorded as the ticket's first acceptance criterion.
_Avoid_: spec update, docs step

**Pass criterion**:
The concrete check that shows a requirement is met: a named test case, or what an inspection, analysis or demonstration must show.
_Avoid_: acceptance criteria (those belong to a ticket), fit criterion

**Drift**:
A change to what the code observably does that its Requirements don't reflect.
_Avoid_: spec drift, docs lag

**Spec**:
A one-off description of what a single feature will change, written before the work and not maintained afterwards.
_Avoid_: requirements, PRD
