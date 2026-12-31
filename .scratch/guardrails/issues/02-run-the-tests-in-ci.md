# 02: Run the tests in CI

**What to build:** A push or pull request on GitHub runs the full test suite, so code is checked when Claude is not the one committing it. Today the repo has no CI, and its only guard is a Claude Code hook.

The job runs on Linux, which also tests the standard that results are the same on every OS. The suites have been timed and worked on Windows, so expect some to fail there. A real difference in behaviour is fixed; a suite that can't run on Linux is reported to the user before anything is skipped. The browser check for the Ticket board's page stays manual.

The workflow checks out the full git history (`fetch-depth: 0` in `actions/checkout`): the template checks compare the frozen copies with the templates as they were before the last format bump, and fail on a shallow clone.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] A workflow runs the full suite on pushes and pull requests, and fails when a suite fails
- [x] Every suite passes there, or the ticket's notes name what doesn't run and the user's decision on it
- [x] A deliberately failing case turns a run red, tried once
- [x] The workflow doc says what CI runs
- [x] A run on GitHub has passed. This needs a push, which needs the user's approval: until then leave this box unticked and set `Status: ready-for-human`

## Notes

`.github/workflows/tests.yml`, runs on `ubuntu-latest`, on 2026-12-31:

- [First run](https://github.com/Stoops-ML/stoops-skills/actions/runs/53021540244) (`b663540`): 9 suites passed, `trace-check.test.sh` failed five `tree:` cases. Cause: its repos had no git identity, so their commits failed on a runner. The same suite failed on Windows with `HOME` empty and `GIT_CONFIG_NOSYSTEM=1`. No difference in behaviour between the OSes turned up.
- [With the identity set](https://github.com/Stoops-ML/stoops-skills/actions/runs/53022124835) (`0f43b2f`): all 10 suites passed in 36 s; `drift-check.test.sh` 532 passed, 0 failed, 0 skipped.
- [Deliberately failing case](https://github.com/Stoops-ML/stoops-skills/actions/runs/53022581841), a `check … false` added to `req-check.test.sh` on a throwaway branch, since deleted: the suite and the run failed.
- The runs above are on the push trigger. The `pull_request` trigger [passed too](https://github.com/Stoops-ML/stoops-skills/actions/runs/53022988871) on `0f43b2f`, on pull request 15, which was opened by accident and closed.
- One check doesn't run there: `templates.test.sh` skips its README skill-name check when `mattpocock-skills` isn't installed. No suite is skipped.
