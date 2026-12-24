# 02: `--html` opens the page in the browser

**What to build:** `/ticket-board --html` opens the page it wrote in the default browser. `--no-open` writes it without opening it, for scripts and tests. When the browser can't be opened the page is still written, its path is still printed and the run still succeeds. See the spec's "Opening the page" decision.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] `--html` runs the platform's opener exactly once, with the written page (`tests/ticket-board.test.sh`, with a stub opener on `PATH`)
- [x] `--html --no-open` never runs the opener; `--no-open` without `--html` is accepted and changes nothing (same)
- [x] An opener that fails, and no opener at all, both still exit 0 with `Page: <path>` as the last line and nothing from the opener in the output (same)
- [x] An unknown Feature name writes no page and opens nothing (same)
- [x] An input today's tests don't cover: a repo whose path contains a space gives the opener the right file (same)
- [x] The run doesn't wait for the browser to close (same, with a stub opener that sleeps)
- [x] No test or check in the repo opens a real window: every existing `--html` run in the suites uses `--no-open` or a stub, including the process-count suite and the browser check if it exists by then
- [x] `bash tests/ticket-perf.test.sh` passes, with the `--html` bound raised by at most one, and it still counts the opener's start
- [x] The usage line, the script's header and the `ticket-board` skill name `--no-open`
- [x] The page really opens on Windows from Git Bash (manual)
- [x] `bash tests/all.sh --since <base>` passes

## Comments

Worked on 2026-12-24, base `8b64aad`.

- The `--html` bound stayed at 5: the run makes 4 process starts, the opener's included.
- Git for Windows' bash 5.3 reports `OSTYPE=cygwin`, so the Windows branch matches `msys` and `cygwin`.
- Manual check: `board.sh --html` run from Git Bash on this repo, after which a Chrome window titled "Ticket board" was open.
- `bash tests/page-check.sh`: all passed (500 tickets loaded in 238 ms, filtered in 47 ms).
- Full run, `bash tests/all.sh`, before the review: all passed, `drift-check.test.sh` 198 passed. It took 407 s, over the 300 s budget. After the review fixes, `bash tests/all.sh --since 8b64aad` passed.
- Review fix: `explorer.exe` opened Documents for a path with a comma, so Windows uses `rundll32.exe url.dll,FileProtocolHandler`. Checked by hand with a path holding a comma, spaces and `&`, and again on this repo; both opened the page in Chrome.
- Left as is: in real Cygwin (not Git for Windows) `pwd -W` fails and the opener would get a wrong path. The spec doesn't list it.
