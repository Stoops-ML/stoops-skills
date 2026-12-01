# 10: User guide outline and diagram

Type: prototype
Status: resolved
Blocked by: 09

## Question

What exactly goes in the repo `README.md` guide? Draft a rough outline and the mermaid flowchart to react to, settling:

- The sections and their order (install, the idea → ship flow, the requirements-first step, conforming an existing repo, what's-next, links to Matt's docs for his standalone skills).
- What the flowchart shows. Starting point: the route through "What's-next decision table" (07), from setup → conform → grill → spec → tickets → implement → review → ship → retro → clear, with the on-ramps (`/diagnosing-bugs`, `/triage`, `/wayfinder`) merging in and the Requirements step highlighted. Decide whether the diagram mirrors that table node for node or stays coarser, and whether what's-next itself appears in it.
- How the Requirements step shows up without its own skill. "Trial Matt's spec and ticket skills against the convention" (09) found no wrappers are needed, so the step rides inside `/to-spec`, `/to-tickets` and `/implement` (via `CLAUDE.md`) rather than being a node of its own.

The install section can hold a placeholder until plugin distribution is settled.

## Answer

Settled by prototype (2026-12-01). Prototype: `.scratch/spec-driven-workflow/prototypes/README.PROTOTYPE.md` on branch `prototype/user-guide` (not merged). Its Variant A is the chosen diagram.

**Sections, in order:**

1. **Install**: a placeholder until plugin distribution is settled. It notes that mattpocock-skills must be installed first.
2. **The flow, idea to ship**: the flowchart, then a short walk through it: which skill to type at each step, and which ones only the user can start.
3. **The requirements-first step**: Requirements vs the Spec and where they live, one example requirement block, the status lifecycle and which skill sets each status, a note that the rules sit in `CLAUDE.md` rather than in a skill, the drift check (what it blocks, the exempt list, `.drift-ignore`, the trailer, human commits never checked), and what `/code-review` checks.
4. **Conforming an existing repo**: four steps (`/setup-matt-pocock-skills` started by the user, `/conform` and approve the areas, review each area, re-run to resume or upgrade) plus the notes: code wins, conflicts become `needs-triage` issues, existing tests keep their names, old IDs become Legacy IDs.
5. **Not sure what's next?**: `/whats-next` recommends one step from the repo and the conversation. A short table of its most common answers (not all 20 rules), and a note that it forgets the conversation after `/clear`.
6. **Matt's other skills**: one line each, linking to Matt's docs, for the skills not in the diagram.

**The flowchart is coarse, not node for node with the what's-next table.** It shows stages: `/setup-matt-pocock-skills` → `/conform` (existing repos only) → idea → `/grill-with-docs` → `/to-spec` → `/to-tickets` → `/implement` → `/code-review` → `/pr` or merge → `/retro` → `/clear`, which loops back to the next idea. On-ramps merge in: `/wayfinder` joins at `/to-spec`; `/triage` and `/diagnosing-bugs` join at `/implement`, with the edge labelled "requirement written as approved" (from 04: work without a Spec writes its requirement as *approved*). The full rule table stays in `/whats-next`, so the diagram doesn't go stale when the table changes.

**`/whats-next` is a side-note node**, not connected to the flow: "ask at any point".

**The Requirements step is a highlighted band**: a subgraph titled "Requirements first" around `/to-spec`, `/to-tickets` and `/implement`. Each node is labelled with the status it sets (proposed / approved / implemented). The drift hook hangs off `/implement` as a dotted note. No skill backs the step, so it has no node of its own.
