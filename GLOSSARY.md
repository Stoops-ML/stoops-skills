# Stoops Skills

A Claude Code plugin that sits on top of mattpocock-skills and adds a spec-driven workflow, where Claude's commits are checked and reviewed against the documented Requirements.

## Language

**Requirements**:
The living description of what one area of the system does now, kept in step with the code. The root keeps the Requirements for what no single Component owns, and each Component keeps its own.
_Avoid_: living spec, spec (for this meaning)

**Area**:
A part of the system whose behaviour one Requirements file describes, named by a three-letter area code that no other area in the repo has. Each requirement belongs to exactly one area. An area owns source paths, and no source path has two owners. A Component's area owns only paths inside that Component.
_Avoid_: module, component (for this meaning), section

**Conform**:
To bring a repo onto the spec-driven workflow by installing its conventions and, when the repo already has source, drafting its Requirements from the code as it is now, area by area, for a person to review. A repo with no source is conformed by the install alone.
_Avoid_: migrate, onboard, backfill

**Requirement ID**:
The stable identifier of a single requirement, in the form `req-xxx-nnn`, where `xxx` is a three-letter area code and `nnn` a zero-padded number unique within that area.
_Avoid_: spec ID, requirement number

**Legacy ID**:
An identifier a requirement carried before the repo adopted Requirement IDs, kept as an alias so existing references still trace to it. It is history: it stays as written even after the old scheme retires, splits or replaces that ID. While the old scheme is still maintained (until its Legacy requirements docs are retired), what replaced a retired ID is recorded in the old scheme itself, such as a `Replaced by:` clause on the retired entry, so tools and readers can follow it.
_Avoid_: old ID, external ID

**Legacy requirements doc**:
A document that described what the system should do before the repo was conformed, replaced by Requirements once its Areas are reviewed and then deleted. Its Legacy IDs live on as aliases on the requirements that replaced it.
_Avoid_: legacy spec, old spec

**Statement**:
The text of a requirement that says what the system shall do: everything between its `### req-…` heading and its first attribute line. It holds exactly one "shall". A retired requirement's statement is no longer checked.
_Avoid_: requirement text, description

**Requirement status**:
Where a requirement stands in its lifecycle: proposed, approved, implemented, or retired. A retired requirement stays in place and its Requirement ID is never reused. It is retired when its heading is struck through or its status says so; a requirement that is not retired is active. Whether a requirement is verified is not a status: it is found by checking the requirement's pass criterion, never recorded.
_Avoid_: state, deleted requirement, verified (as a status)

**Requirements-first step**:
The part of a ticket that updates the affected requirements before any tests or code are written, recorded as the ticket's first acceptance criterion.
_Avoid_: spec update, docs step

**Pass criterion**:
The concrete check that shows a requirement is met: one or more named test cases, or what an inspection, analysis or demonstration must show.
_Avoid_: acceptance criteria (those belong to a ticket), fit criterion

**Trace**:
The link between a requirement and the test that checks it: the test named in its Verification, and the Requirement ID cited in the test. A trace is broken when either end doesn't resolve.
_Avoid_: traceability matrix, coverage

**Citation**:
A Requirement ID written in a source comment beside the code that satisfies it, so the implementation of a requirement can be found by searching for its ID. A citation is stale when its ID doesn't resolve to a live requirement. Not part of a Trace.
_Avoid_: tag, annotation, code trace

**Drift**:
A change to what the code observably does that its Requirements don't reflect.
_Avoid_: spec drift, docs lag

**Spec**:
A one-off description of what a single feature will change, written before the work and not maintained afterwards.
_Avoid_: requirements, PRD

**User story**:
A statement of who wants a behaviour and why, written in a Spec before the work and kept unchanged afterwards as a record of where requirements came from. It is not a requirement and is never maintained.
_Avoid_: requirement, need

**Stories file**:
The file in `docs/stories/`, the root's or a Component's (whichever holds the Spec), holding a Spec's user stories, copied exactly as written and never edited afterwards. A requirement written from a Spec names it as its `Source:`.
_Avoid_: story store, backlog

**Ticket**:
One unit of work to be done for a feature, written as its own file and carrying a ticket status.
_Avoid_: issue (for this meaning), task

**Ticket status**:
Where a ticket stands: needs-triage, needs-info, ready-for-agent, ready-for-human, claimed, resolved, or wontfix. Whether a ticket is blocked is not a status: it is found from the tickets it waits on, never recorded.
_Avoid_: state, label, blocked (as a status)

**Open ticket**:
A ticket whose status is neither resolved nor wontfix.
_Avoid_: unresolved ticket, active ticket

**Ticket board**:
The view of every feature's tickets and their statuses, across the repo's root and every Component, with closed tickets hidden until asked for.
_Avoid_: dashboard, backlog

**Feature**:
One effort whose tickets, Spec and map are kept together in a directory of one `.scratch/`, the root's or a Component's, and which the Ticket board groups by. A root Feature is named by its bare name and a Component's as `<component>/<feature>`, so two Features of the same name in different places stay apart.
_Avoid_: epic, project, effort

**Component**:
A subfolder of the repo with its own `.scratch/` or its own `docs/requirements/`, where part of a monorepo keeps its own work. The root is not a Component. Components may sit inside one another, and each file and ticket belongs to the nearest one above it, or to the root when it is in none. Components are found from the repo's files, never listed; ignored folders, installed dependencies, nested repos and worktrees hold none.
_Avoid_: package, module, workspace, subproject

**Conformed Component**:
A Component with a `docs/requirements/README.md`, which holds its Area table. A file's Requirements ownership and the `docs/` exemption go by the nearest conformed Component above it, or by the root.
_Avoid_: installed component, adopted component

**Root-only install**:
An install in which no Component is conformed, so every Area is the root's. `/conform` can move its Areas into Components.
_Avoid_: flat install, single-repo install

**Completed feature**:
A Feature that has tickets, none of them an Open ticket.
_Avoid_: closed feature, finished feature, done feature
