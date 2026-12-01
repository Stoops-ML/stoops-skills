# 10: User guide outline and diagram

Type: prototype
Status: open
Blocked by: 09

## Question

What exactly goes in the repo `README.md` guide? Draft a rough outline and the mermaid flowchart to react to, settling:

- The sections and their order (install, the idea → ship flow, the requirements-first step, conforming an existing repo, what's-next, links to Matt's docs for his standalone skills).
- What the flowchart shows. Starting point: the route through "What's-next decision table" (07), from setup → conform → grill → spec → tickets → implement → review → ship → retro → clear, with the on-ramps (`/diagnosing-bugs`, `/triage`, `/wayfinder`) merging in and the Requirements step highlighted. Decide whether the diagram mirrors that table node for node or stays coarser, and whether what's-next itself appears in it.
- How the Requirements step shows up without its own skill. "Trial Matt's spec and ticket skills against the convention" (09) found no wrappers are needed, so the step rides inside `/to-spec`, `/to-tickets` and `/implement` (via `CLAUDE.md`) rather than being a node of its own.

The install section can hold a placeholder until plugin distribution is settled.
