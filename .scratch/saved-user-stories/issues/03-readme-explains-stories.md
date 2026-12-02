# 03: User guide explains where stories are kept

Status: ready-for-agent
Blocked by: 01

## What to build

A reader of the README learns where user stories are saved after `/to-spec` and that they are frozen, not maintained and not requirements. The README's worked example shows a requirement whose `Source:` names a stories file, and the README says that a repo which doesn't keep scratch loses nothing, because the trace goes through the stories file. The README's existing structure check still passes.

## Acceptance criteria

- [ ] The README says where stories are saved, that the file is written once and never maintained, and that it is not a requirement.
- [ ] The README's worked example uses a stories file as `Source:`.
- [ ] The README's structure check passes, and its links resolve.
- [ ] No new term is used that `GLOSSARY.md` doesn't define.
