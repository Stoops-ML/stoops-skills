# 03: User guide explains where stories are kept

Status: resolved
Blocked by: 01

## What to build

A reader of the README learns where user stories are saved after `/to-spec` and that they are frozen, not maintained and not requirements. The README's worked example shows a requirement whose `Source:` names a stories file, and the README says that a repo which doesn't keep scratch loses nothing, because the trace goes through the stories file. The README's existing structure check still passes.

## Acceptance criteria

- [x] The README says where stories are saved, that the file is written once and never maintained, and that it is not a requirement.
- [x] The README's worked example uses a stories file as `Source:`.
- [x] The README's structure check passes, and its links resolve.
- [x] No new term is used that `GLOSSARY.md` doesn't define.

## Trial notes

- Added a `### Where user stories are kept` subsection under the requirements-first step (not a new `##`, so the six-section check holds) and changed the worked example's `Source:` to `docs/stories/login-hardening.md`.
- `bash tests/templates.test.sh` passes, including the README section-order and skill-name checks. The only README link, `#conforming-an-existing-repo`, still resolves. Prose reads correctly (manual).
- The README uses only terms `GLOSSARY.md` defines (Spec, Requirements, User story). Review found "stories file" undefined and the User story entry uncommitted; the review follow-up adds a **Stories file** entry and commits `GLOSSARY.md`.
