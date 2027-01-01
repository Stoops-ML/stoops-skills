# 04: CI runs the browser check

**What to build:** Every push and pull request drives the Ticket board's page in Chrome on Linux, and the run is red when a case fails, so a broken page is caught without anyone remembering to run the check.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] CI runs every group of the browser check except `speed`, which needs an otherwise idle machine. A group added later is run without editing the workflow.
- [ ] A failing case makes the run red, and so does a check that can't run (no Chrome, no `uv`).
- [ ] `bash tests/page-check.sh` run by hand still runs every group, and still takes group names.
- [ ] A case that behaves differently on Linux is fixed, not skipped. One that can't run there is reported to the user before anything is skipped.
- [ ] The workflow doc, the trials doc and the workflow file say what CI runs.
- [ ] A run on GitHub has passed. This needs a push, which needs the user's approval: until then leave this box unticked and set `Status: ready-for-human`.
