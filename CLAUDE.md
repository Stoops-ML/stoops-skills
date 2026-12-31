## Agent skills

### Issue tracker

Issues and specs live as local markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## Workflow

Running the tests and the order of `/implement` and `/code-review`: see `docs/agents/workflow.md`. Trying `/conform` in a scratch repo and the other checks run by hand: see `docs/agents/trials.md`. After `/implement` commits, review with `/mattpocock-skills:code-review <base>` (the plain `/code-review` reviews only the base commit) using its parallel Standards and Spec sub-agents, then set the ticket's `Status: resolved` in the follow-up commit.

The plugin version changes only when the user asks for a release: see "Plugin version and releases" in `docs/agents/workflow.md`.
