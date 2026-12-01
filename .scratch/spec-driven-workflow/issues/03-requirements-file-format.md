# 03: Requirements file format

Type: grilling
Status: open
Blocked by: 08

## Question

What does a `docs/requirements/<area>.md` file look like, following the lightweight requirements-engineering subset that "Requirements engineering practice" (08) recommends?

- What sections does the file have, and how is a single requirement laid out: EARS-style statement, Requirement ID, rationale, verification method, status, and any Legacy ID?
- Which EARS patterns are allowed, and how strictly are they enforced?
- How are the optional attributes (priority, source, stakeholder, FR/NFR typing) switched on for a repo, and where are they shown?
- Does the requirement type belong in the Requirement ID (e.g. `req-aut-fr-003`), or does `req-xxx-nnn` stand?
- How are the statuses (proposed → approved → implemented → verified → retired) recorded, and how does a retired requirement look?
- How are three-letter area codes chosen and recorded in `docs/requirements/README.md`, and how is a clash between two areas avoided?
