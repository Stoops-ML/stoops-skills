# 09: Conform installs a monorepo

**What to build:** Running `/conform` on an unconformed monorepo proposes its Components and Areas, and installs them in one commit after approval. See `.scratch/monorepo/spec.md`.

**Blocked by:** 08

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The `conform` skill proposes Components from workspace manifests, subfolder manifests and `.scratch/` folders, and the user edits the list before anything is written
- [ ] Areas are proposed within each Component and at the root, with every non-exempt source path in exactly one Area or ignored
- [ ] One commit installs the root README, each Component's README and drift ignore file, and one progress file at the root
- [ ] A repo with no Components, and a repo with no source, install as before
- [ ] A lost progress file is rebuilt from every drift ignore file
- [ ] A scratch monorepo setup and check script covers the install, and the trial is run and noted
- [ ] `bash tests/all.sh --since <base>` passes
