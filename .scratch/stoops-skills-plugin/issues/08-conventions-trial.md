# 08: Conventions trial: `/to-spec` → `/to-tickets` → `/implement` → `/code-review`

**What to build:** Proof that Matt's unmodified skills carry the requirements-first step from the installed conventions alone, with the drift check active. Where a skill doesn't follow the convention, the installed convention text is fixed (`CLAUDE.md` section, README format part or `CODING_STANDARDS.md` section) until it does. Trial 09 on the wayfinder map is prior art for the first two skills.

Spec: `.scratch/spec-driven-workflow/spec.md` (Where the rules live; Status through the flow; Review rules; Testing Decisions § Conventions; user stories 24–41, 57–63).

**Blocked by:** 04 (Drift check: commit forms and trailer strictness), 06 (`/conform`: draft and review one Area)

**Status:** ready-for-agent

- [ ] In a scratch repo conformed with `/conform`, a small feature runs through `/to-spec`, `/to-tickets`, `/implement` and `/code-review`, all unmodified
- [ ] `/to-spec` writes new requirements into their area file as *proposed* with real IDs and `test: TBD`, keeps changes and retirements in the Spec, splits error behaviour into its own requirement, and adds `## Requirements changes` mapping every behaviour-changing story or decision
- [ ] `/to-tickets` opens every ticket with the requirements-first criterion in one of the spec's two forms
- [ ] `/implement` sets requirements *approved* first, writes tests named with the Requirement ID before code, and sets *implemented* with the pass criterion filled in, in the commit that lands the code. Source is appended without duplicates
- [ ] A multi-commit ticket passes the drift check commit by commit (*approved* first, trailer in the middle, *implemented* last)
- [ ] A retirement lands in the same commit as the code removal and deletes the tests carrying its ID
- [ ] Spec-less work (a bug fix) writes its requirement straight in as *approved*
- [ ] `/code-review` raises each review flag from the spec when given a range seeded with that fault. That includes a misused "unchanged" trailer, code for a *proposed* requirement, an *approved*-not-*implemented* requirement, an *implemented* `test` requirement with no test, a leftover `TBD`, and quality and whole-set issues
- [ ] Any convention text changed because of the trial is updated in the plugin's installed conventions, and the format version is bumped if this is after a release
- [ ] Findings are recorded in this ticket under `## Comments`
