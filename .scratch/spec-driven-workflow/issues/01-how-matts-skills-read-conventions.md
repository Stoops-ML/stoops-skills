# 01: How Matt's skills read repo conventions

Type: research
Status: resolved
Blocked by: None

## Question

Which mattpocock-skills (1.3.1) read this repo's convention docs (`docs/agents/*.md`, `CLAUDE.md`, `GLOSSARY.md`), and at what point in their process? For `/to-spec`, `/to-tickets`, `/implement`, `/implement-spec`, `/tdd`, `/code-review` and `/setup-matt-pocock-skills` specifically:

- Where could a "requirements first" rule be added to these docs so the skill reliably follows it (e.g. the ticket template, acceptance criteria order, `/tdd` test naming)?
- Would `/code-review`'s Spec axis find `docs/requirements/<area>.md` from its search order, or does it need to be told?
- Which skills would ignore such a rule however it's written, and so need a wrapper?

Answer against the skill source files, citing each one.

## Answer

Full findings: branch `research/matt-skills-conventions` (commit 1c491e3), file `.scratch/spec-driven-workflow/research/01-how-matts-skills-read-conventions.md`.

1. None of Matt's skills reads `docs/agents/*.md` by path; they rely on pointers in `CLAUDE.md`. Rules reliably reach them through `CLAUDE.md`, files read at a named step (`GLOSSARY.md`, ADRs, `CODING_STANDARDS.md`), and the ticket text.
2. `/code-review`'s Spec axis won't find `docs/requirements/<area>.md` (it matches files named after the branch or feature). It always reads `CODING_STANDARDS.md`, so the requirements rule belongs there, under its Standards check. Its commit list (`git log --oneline`) hides trailers, so the rule must tell the reviewer to read full commit messages.
3. `/implement` and `/implement-spec` read no convention docs and follow the ticket, so the ticket carries the rule. `/to-tickets` has a fixed built-in template that may override a convention: a wrapper is a maybe, to settle with a trial run.
4. `/tdd` reads `GLOSSARY.md` and ADRs when exploring, so it can pick up Requirement ID test names, but it has no step for updating Requirements first; that has to come from the ticket.
5. Re-running `/setup-matt-pocock-skills` can rewrite its own docs and its `CLAUDE.md` section, so stoops-skills rules need their own files and their own `CLAUDE.md` section. Five of the seven skills studied can only be started by the user, so a wrapper can't hand off to them, only tell the user which one to run.

Effect on charting: steering through `docs/agents/*.md` alone won't work. The rules go in `CLAUDE.md` (own section), `CODING_STANDARDS.md`, and the ticket template. Carried into "How a ticket carries the requirements-first step" (04).
