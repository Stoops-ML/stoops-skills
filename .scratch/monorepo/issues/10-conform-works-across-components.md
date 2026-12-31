# 10: Drafting, ADR pass and retiring across Components

**What to build:** Every step of `/conform` after the install works for an Area, ADR or legacy requirements doc in any Component. See `.scratch/monorepo/spec.md`.

**Blocked by:** 09

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] Drafting an Area writes its file in its Component with Component-relative paths, and reads the ADRs of that Component and the root
- [ ] Gap and bug tickets go in the Component's `.scratch/conform/`
- [ ] The ADR pass covers the root and every Component, each with its own numbering
- [ ] The retire step finds legacy requirements docs in any Component, writes what is kept in the right Component, fixes links across the repo, and waits for open tickets wherever they are filed
- [ ] The trial on a scratch monorepo drafts an Area in a Component and retires a doc, and is noted
- [ ] `bash tests/all.sh --since <base>` passes
