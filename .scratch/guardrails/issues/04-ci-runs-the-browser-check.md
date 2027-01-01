# 04: CI runs the browser check

**What to build:** Every push and pull request drives the Ticket board's page in Chrome on Linux, and the run is red when a case fails, so a broken page is caught without anyone remembering to run the check.

**Blocked by:** None (can start immediately)

**Status:** ready-for-human

- [x] CI runs every group of the browser check except `speed`, which needs an otherwise idle machine. A group added later is run without editing the workflow.
- [x] A failing case makes the run red, and so does a check that can't run (no Chrome, no `uv`).
- [x] `bash tests/page-check.sh` run by hand still runs every group, and still takes group names.
- [ ] A case that behaves differently on Linux is fixed, not skipped. One that can't run there is reported to the user before anything is skipped.
- [x] The workflow doc, the trials doc and the workflow file say what CI runs.
- [ ] A run on GitHub has passed. This needs a push, which needs the user's approval: until then leave this box unticked and set `Status: ready-for-human`.

## Comments

Checked by hand on the Windows laptop, 2027-01-01:

- `bash tests/page-check.sh` (every group): 436 cases passed, exit 0. `bash tests/page-check.sh list`: only that group.
- A board script that doesn't exist (`PAGE_CHECK_BOARD`): exit 1. A Chrome that doesn't exist (`PAGE_CHECK_CHROME`), `uv` not on `PATH`, an unknown or missing group after `--except`: exit 2.
- `bash tests/all.sh --since 66cc0aa`: `req-check` and `syntax-check` passed.

Nothing has run on Linux yet: the laptop has neither WSL nor Docker, so the fourth and sixth boxes wait for a GitHub run.

To finish: push `feat/ci-browser-check`, then check that the `page` job of the `tests` workflow passes (`gh run list --branch feat/ci-browser-check`). A case that fails only there is to be fixed, not skipped.

`main`'s run for the merge of pull request #20 failed in one `drift-check.test.sh` case (`PowerShell: trailer: a mention earlier in the body is denied with message 4`), which had passed on the pull request. It isn't part of this ticket, but it can turn the `tests` job red on this branch too.
