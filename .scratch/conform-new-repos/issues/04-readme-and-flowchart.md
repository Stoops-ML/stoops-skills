# 04: README and flowchart match the tooling

Status: resolved
Blocked by: 02

## What to build

The README tells one story for every repo: run `/setup-matt-pocock-skills`, then `/conform`. Step 1 of the walkthrough says so and no longer says a new repo goes straight to its first idea. The flowchart drops the dotted "new repo" bypass, so `/conform` sits on the path for every repo. A short note in the drift-check section says a scaffold commit made before any idea (such as one from `npm init`) passes with the `Requirements: unchanged — <reason>` trailer, since no new exemption is added. The "Conforming an existing repo" section says what happens in a repo with no source: nothing to propose, just the install.

## Acceptance criteria

- [x] README step 1 says every repo runs `/conform` after Matt's setup.
- [x] The flowchart has no separate "new repo" path around `/conform`, and still renders (valid mermaid). Checked by reading, not rendered.
- [x] The scaffold-commit note is in the README and names the trailer.
- [x] The no-source behaviour is described in the conforming section.
- [x] No claim in the README contradicts `/whats-next` rule 5 or the installed conventions.
- [x] The README structure check passes.

## Notes

The edits had already landed in d21c857 (README step 1, flowchart without the "new repo" bypass, scaffold-commit note in the drift-check section, no-source paragraph in the conforming section). This pass checked each criterion against the README. `bash tests/templates.test.sh` passes with no failures. Step 1 and the no-source paragraph agree with `/whats-next` rule 5 (`conformed=no` gives `/conform`).
