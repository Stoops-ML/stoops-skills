# 04: How a ticket carries the requirements-first step

Type: grilling
Status: open
Blocked by: 01, 03

## Question

How does the requirements-first step pass through the main flow (`/to-spec` → `/to-tickets` → `/implement` or `/implement-spec` → `/code-review`)?

- What does the Spec say about which Requirements it changes, and in what form (new Requirement IDs, edits, retirements)?
- What does each ticket's acceptance criteria say about the Requirements update, and where in the ticket?
- Exactly what goes in our own `CLAUDE.md` section, in `CODING_STANDARDS.md` and in the ticket template (ticket 01 found `docs/agents/*.md` alone won't reach the skills). Does `/to-tickets` follow the requirements-first template from a convention, or does it need a stoops-skills wrapper (settle with a trial run)?
- How does a Requirements update land with its code (same commit, or a commit before it)?
- Which skill moves a requirement through each status: who sets *proposed* (the Spec?), *approved* (the ticket's first step), *implemented* (when the code lands) and *retired*? ("Requirements file format" (03) dropped *verified*: verification is checked against the pass criterion, never stored.)
- Who fills in a `TBD` pass criterion before *implemented*, and who appends the Spec or issue to a requirement's `Source:` list when it changes it?
