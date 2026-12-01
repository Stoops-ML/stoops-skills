# 08: Conventions trial: `/to-spec` → `/to-tickets` → `/implement` → `/code-review`

**What to build:** Proof that Matt's unmodified skills carry the requirements-first step from the installed conventions alone, with the drift check active. Where a skill doesn't follow the convention, the installed convention text is fixed (`CLAUDE.md` section, README format part or `CODING_STANDARDS.md` section) until it does. Trial 09 on the wayfinder map is prior art for the first two skills.

Spec: `.scratch/spec-driven-workflow/spec.md` (Where the rules live; Status through the flow; Review rules; Testing Decisions § Conventions; user stories 24–41, 57–63).

**Blocked by:** 04 (Drift check: commit forms and trailer strictness), 06 (`/conform`: draft and review one Area)

**Status:** ready-for-agent

- [x] In a scratch repo conformed with `/conform`, a small feature runs through `/to-spec`, `/to-tickets`, `/implement` and `/code-review`, all unmodified (done by hand, see Comments)
- [x] `/to-spec` writes new requirements into their area file as *proposed* with real IDs and `test: TBD`, keeps changes and retirements in the Spec, splits error behaviour into its own requirement, and adds `## Requirements changes` mapping every behaviour-changing story or decision
- [x] `/to-tickets` opens every ticket with the requirements-first criterion in one of the spec's two forms
- [x] `/implement` sets requirements *approved* first, writes tests named with the Requirement ID before code, and sets *implemented* with the pass criterion filled in, in the commit that lands the code. Source is appended without duplicates
- [x] A multi-commit ticket passes the drift check commit by commit (*approved* first, trailer in the middle, *implemented* last)
- [x] A retirement lands in the same commit as the code removal and deletes the tests carrying its ID
- [x] Spec-less work (a bug fix) writes its requirement straight in as *approved*
- [x] `/code-review` raises each review flag from the spec when given a range seeded with that fault. That includes a misused "unchanged" trailer, code for a *proposed* requirement, an *approved*-not-*implemented* requirement, an *implemented* `test` requirement with no test, a leftover `TBD`, and quality and whole-set issues
- [x] Any convention text changed because of the trial is updated in the plugin's installed conventions, and the format version is bumped if this is after a release
- [x] Findings are recorded in this ticket under `## Comments`

## Comments

**Honesty note: not run end to end by the real skills.** `/to-spec`, `/to-tickets` and `/implement` can only be started by the user, and a nested `claude -p` run is refused in auto mode. I followed Matt's unmodified `SKILL.md` text by hand in a scratch repo, with only the installed conventions (`CLAUDE.md` section, README, `CODING_STANDARDS.md`) in view for the rules. So this shows the convention text is sufficient for a careful reader, not that the real skills follow it. Re-run with the real skills when convenient. `/code-review` was followed as written: two parallel sub-agents (Standards, Spec) on the seeded range.

Scratch repo: `C:\Users\tavai\Documents\stoops-trial-08` (built with `tests/conform-trial-setup.sh --installed`, then `aut` written by hand as a reviewed Area with three implemented requirements). Feature "lockout reset": add `req-aut-004` and `005` (error behaviour split out), change `001` (3 → 5), retire `002`.

- **To-spec**: Spec at `.scratch/lockout-reset/spec.md`; new requirements written as *proposed* with `test: TBD`; change and retirement stayed in the Spec. Slip of mine: I wrote `### Requirements changes` (inside Implementation Decisions) instead of `## Requirements changes` after it. The rule says `##`; not a convention gap.
- **To-tickets**: `01-clear-on-success` (add 004, 005; change 001) and `02-remove-audit` (retire 002) both open with the requirements-first form. A third ticket for a spec-less bug fix used "add: written as approved, no Spec".
- **Ticket 01, four commits**, each checked against `hooks/drift-check.sh` fed the commit command: approve 001/004/005 (area file only, allowed); rename of a constant under `Requirements: unchanged — pure rename of a constant` (denied without the trailer, allowed with it); tests named with the IDs written first (4 of 6 failed, as expected); then code plus statuses *implemented* with criteria filled in, one commit. Source for 001 gained the Spec path once, no duplicates.
- **Retirement (ticket 02)**: one commit changed the heading to `### ~~req-aut-002~~ … (retired)`, set `Retired:`, removed the code and deleted the test carrying the ID.
- **Bug fix**: `req-aut-006` written as *approved* straight away (no Spec), then *implemented* in the commit that lands code and test.
- **Code review**: range `aeaf1ac..HEAD` on branch `seeded` (six commits, one fault each). Standards axis found: the misused "unchanged" trailer, code for proposed `007`, approved-not-implemented `008`/`011`/`012`/`013`, `009` implemented with a test that doesn't exist, `010` implemented with `TBD`, and the quality and whole-set faults (`011` malformed with a restating rationale, `013` contradicting `001`, `012` duplicating `004`). Spec axis separately called out the same drift against the Spec plus scope creep. All seeded flags were raised.
- **Finding (fixed)**: the installed `CLAUDE.md` section said nothing about retirements or spec-less work, so I had to take both from the plugin Spec rather than the installed text. Rule 4 in `templates/claude-md-section.md` now covers both (still five rules, 15 lines). The section is replaced whole on every `/conform` run, and the plugin is unreleased (no tag), so no format version bump.
- **Observation**: the Spec axis of `/code-review` found the spec via the `.scratch` path I named in the prompt; with a real run it needs the commit messages or the user to point at it. Area files were read by the Standards axis only because `CODING_STANDARDS.md` names them, which is the design.
