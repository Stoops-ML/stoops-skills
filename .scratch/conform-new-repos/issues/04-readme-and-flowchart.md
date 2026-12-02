# 04: README and flowchart match the tooling

Status: resolved
Blocked by: 02

## What to build

The README tells one story for every repo: run `/setup-matt-pocock-skills`, then `/conform`. Step 1 of the walkthrough says so and no longer says a new repo goes straight to its first idea. The flowchart drops the dotted "new repo" bypass, so `/conform` sits on the path for every repo. A short note in the drift-check section says a scaffold commit made before any idea (such as one from `npm init`) passes with the `Requirements: unchanged — <reason>` trailer, since no new exemption is added. The "Conforming an existing repo" section says what happens in a repo with no source: nothing to propose, just the install.

## Acceptance criteria

- [ ] README step 1 says every repo runs `/conform` after Matt's setup.
- [ ] The flowchart has no separate "new repo" path around `/conform`, and still renders (valid mermaid).
- [ ] The scaffold-commit note is in the README and names the trailer.
- [ ] The no-source behaviour is described in the conforming section.
- [ ] No claim in the README contradicts `/whats-next` rule 5 or the installed conventions.
- [ ] The README structure check passes.
