# 04: `--html` writes the data page

**What to build:** `--html` also writes one self-contained HTML file with the board's ticket data embedded as JSON, and prints its path. It honours `--all` and the feature argument, shows when it was generated, is rewritten on every run, and needs no network or server. A plain table renders the data, so the page is already useful before the filters and chart arrive. The file lives in a gitignored directory, so regenerating it never dirties the tree.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: HTML output, Gitignore; user stories 22, 32–38).

**Blocked by:** 03 (`--all` and the feature argument)

**Status:** ready-for-agent

- [ ] `--html` writes the page to `.scratch/.status/index.html`, prints its path, and overwrites it on each run
- [ ] The repo's `.gitignore` ignores that directory, and a run leaves `git status` clean (checked in `tests/ticket-board.test.sh`)
- [ ] The embedded JSON, extracted from the file, equals the expected tickets, with and without `--all` and with a feature argument (checked in `tests/ticket-board.test.sh`)
- [ ] The page shows its generation time and loads no external resource (the no-external-resource check is manual: open the page offline)
- [ ] No ticket file changes (checked by the test)
