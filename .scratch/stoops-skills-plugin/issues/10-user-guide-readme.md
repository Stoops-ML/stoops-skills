# 10: User guide README

**What to build:** The repo `README.md` becomes the full user guide. Someone who knows Claude Code but not Matt's skills can adopt stoops-skills from it alone. It has one mermaid flowchart of the whole idea → ship flow. The Install section already exists from 01. This ticket writes the other five sections and the diagram, describing the plugin as built.

Spec: `.scratch/spec-driven-workflow/spec.md` (User guide; user stories 96–102). Diagram: Variant A on branch `prototype/user-guide`.

**Blocked by:** 04 (Drift check: commit forms and trailer strictness), 07 (`/conform`: re-runs), 09 (`/whats-next`: the decision table)

**Status:** ready-for-agent

- [ ] The six sections are in the spec's order: Install; The flow, idea to ship; The requirements-first step; Conforming an existing repo; Not sure what's next?; Matt's other skills
- [ ] The flowchart follows Variant A:
  - the coarse stages from setup to `/clear` and back
  - `/wayfinder` joining at `/to-spec`
  - `/triage` and `/diagnosing-bugs` joining at `/implement` on an edge labelled "requirement written as approved"
  - a highlighted "Requirements first" subgraph around `/to-spec`, `/to-tickets` and `/implement`
  - the drift hook as a dotted note off `/implement`
  - `/whats-next` as an unconnected "ask at any point" note
- [ ] The diagram renders in GitHub's mermaid preview (or a mermaid renderer of the same version)
- [ ] The flow walk-through says which skills only the user can start
- [ ] The requirements-first section has:
  - an example requirement
  - the status lifecycle and who sets each status
  - a note that the rules live in `CLAUDE.md`, not a skill
  - the drift check (what it blocks, the exempt list, `.drift-ignore`, the trailer, human commits never checked, the minimum Claude Code version)
  - what `/code-review` checks
- [ ] The conforming section gives the four steps plus: code wins, conflicts become `needs-triage` issues, existing tests keep their names, old IDs become Legacy IDs
- [ ] The what's-next section has a short table of common answers and notes that it forgets the conversation after `/clear`
- [ ] Matt's other skills not in the diagram get one line each, with a link to his docs
- [ ] Every statement in the guide matches the built plugin. Where the built plugin differs from the spec, the built plugin wins, and the difference is noted in this ticket
