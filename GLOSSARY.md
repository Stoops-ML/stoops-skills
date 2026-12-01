# Stoops Skills

A Claude Code plugin that sits on top of mattpocock-skills and adds a spec-driven workflow, where the documented requirements always match the code.

## Language

**Requirements**:
The living description of what one area of the system does now, kept in step with the code.
_Avoid_: living spec, spec (for this meaning)

**Requirement ID**:
The stable identifier of a single requirement, in the form `req-xxx-nnn`, where `xxx` is a three-letter area code and `nnn` a zero-padded number unique within that area.
_Avoid_: spec ID, requirement number

**Legacy ID**:
An identifier a requirement carried before the repo adopted Requirement IDs, kept as an alias so existing references still trace to it.
_Avoid_: old ID, external ID

**Requirement status**:
Where a requirement stands in its lifecycle: proposed, approved, implemented, verified, or retired. A retired requirement stays in place and its Requirement ID is never reused.
_Avoid_: state, deleted requirement

**Spec**:
A one-off description of what a single feature will change, written before the work and not maintained afterwards.
_Avoid_: requirements, PRD
