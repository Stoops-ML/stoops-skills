# 02: `--html` opens the page in the browser

**What to build:** `/ticket-board --html` opens the page it wrote in the default browser. `--no-open` writes it without opening it, for scripts and tests. When the browser can't be opened the page is still written, its path is still printed and the run still succeeds. See the spec's "Opening the page" decision.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] `--html` runs the platform's opener exactly once, with the written page (`tests/ticket-board.test.sh`, with a stub opener on `PATH`)
- [ ] `--html --no-open` never runs the opener; `--no-open` without `--html` is accepted and changes nothing (same)
- [ ] An opener that fails, and no opener at all, both still exit 0 with `Page: <path>` as the last line and nothing from the opener in the output (same)
- [ ] An unknown Feature name writes no page and opens nothing (same)
- [ ] An input today's tests don't cover: a repo whose path contains a space gives the opener the right file (same)
- [ ] The run doesn't wait for the browser to close (same, with a stub opener that sleeps)
- [ ] No test or check in the repo opens a real window: every existing `--html` run in the suites uses `--no-open` or a stub, including the process-count suite and the browser check if it exists by then
- [ ] `bash tests/ticket-perf.test.sh` passes, with the `--html` bound raised by at most one, and it still counts the opener's start
- [ ] The usage line, the script's header and the `ticket-board` skill name `--no-open`
- [ ] The page really opens on Windows from Git Bash (manual)
- [ ] `bash tests/all.sh --since <base>` passes
