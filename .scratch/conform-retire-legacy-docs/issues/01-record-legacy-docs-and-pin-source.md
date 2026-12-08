# 01: Install records legacy requirements docs, and drafting pins `Source:` (format v5)

Status: ready-for-agent
Blocked by: None (can start immediately)

## What to build

The format version moves to v5. The Requirements README template's `Source` rule says a `Source:` drawn from a doc is written `<path> @ <sha>` (the commit the doc was read at), and that appending ` @ <sha>` to an existing bare doc path is the one allowed edit to that append-only attribute (ADR 0002).

During the install, right after the Legacy ID patterns are confirmed, the `conform` skill proposes the repo's legacy requirements docs. It looks at files holding confirmed Legacy ID tokens, plus files in doc directories that read as requirements documents (such as `docs/specs/`). It never proposes anything under `.scratch/`, `docs/requirements/`, `docs/stories/`, `docs/adr/` or `docs/agents/`. The user edits the list and confirms it. A non-empty list is written to a new `## Legacy requirements docs` section of `progress.md` with `State: pending`; an empty list writes no section. A repo with no source skips the step.

When drafting an Area, a `Source:` drawn from a doc is written `<path> @ <sha>`, with `<sha>` the commit at `HEAD` when the doc was read.

The trial fixture gains a legacy requirements doc so later tickets can use it.

## Acceptance criteria

- [x] The requirements README template carries the v5 format marker and the pinned `Source` rule, including the one allowed append. `tests/templates.test.sh` checks both and passes.
- [x] The `conform` skill proposes legacy requirements docs after the Legacy ID patterns, never from the excluded directories, and records a confirmed non-empty list in `progress.md` as `## Legacy requirements docs` with `State: pending`. The `progress.md` template in the skill shows the section.
- [x] The no-source path skips the step and writes no section. Manual (read the no-source branch).
- [x] The `conform` skill's draft step writes doc-based `Source:` entries as `<path> @ <sha>`.
- [x] `conform-trial-setup.sh --legacy` adds a `docs/specs/` legacy requirements doc. The doc carries Legacy ID tokens and one section no code covers, and an ADR and another doc link to it. It combines with `--installed` and `--adrs`.
- [x] `conform-trial-check.sh <repo> --legacy` checks that `progress.md` lists the fixture doc under `## Legacy requirements docs` with `State: pending`.
- [x] Trial: install in a `--legacy` scratch repo and draft one Area. `conform-trial-check.sh --legacy` passes, and the drafted area file has a pinned `Source:` for the fixture doc (manual).

## Trial notes

Followed by hand from the repo root: the `conform` skill changed on this branch, so the installed plugin is older, and a nested `claude -p` run is refused in auto mode. Trial repo: `../stoops-trial-legacy-01`, built with `conform-trial-setup.sh ../stoops-trial-legacy-01 --legacy`.

- Step 4 proposed two candidates: `docs/specs/authentication.md` (in `docs/specs/`, holds AUTH-12, AUTH-13, AUTH-14) and `docs/notes.md` (holds AUTH-12). Playing the user, I dropped `docs/notes.md` (general notes, not a requirements doc). Nothing under `docs/adr/` or `docs/agents/` was proposed.
- Install commit, then the ADR pass (nothing to change; `## ADRs` set to `reviewed`), then `aut` drafted, reviewed and committed. Two requirements drew on the fixture doc and carry `Source: docs/specs/authentication.md @ b30384e…` (full sha, the `HEAD` at read time); `git show <sha>:docs/specs/authentication.md` succeeds for both.
- `conform-trial-check.sh <repo> --legacy`: 4/4 ok. `conform-trial-check.sh <repo> aut authentication.md src/auth/login.py src/billing/charge.py`: 10/10 ok.
- Setup combinations tried: `--installed --adrs --legacy` (link appended to `0001-use-postgres.md`), `--legacy` alone (creates `0001-lock-accounts.md`), and `--empty --legacy` in both orders (refused before creating the directory).
- No-source path (manual): `no-source.md` skips step 4, which now holds the proposal, and writes no `progress.md`, so no section is written.
- `templates.test.sh`: the existing "conform never mentions docs/stories" check now allows the one mention in step 4's exclusion list.
- Full suite (`tests/all.sh`): every suite passes; `drift-check.test.sh` 168 passed, 0 failed.
