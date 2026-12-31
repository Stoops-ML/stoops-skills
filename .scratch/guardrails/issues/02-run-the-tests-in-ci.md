# 02: Run the tests in CI

**What to build:** A push or pull request on GitHub runs the full test suite, so code is checked when Claude is not the one committing it. Today the repo has no CI, and its only guard is a Claude Code hook.

The job runs on Linux, which also tests the standard that results are the same on every OS. The suites have been timed and worked on Windows, so expect some to fail there. A real difference in behaviour is fixed; a suite that can't run on Linux is reported to the user before anything is skipped. The browser check for the Ticket board's page stays manual.

The workflow checks out the full git history (`fetch-depth: 0` in `actions/checkout`): the template checks compare the frozen copies with the templates as they were before the last format bump, and fail on a shallow clone.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] A workflow runs the full suite on pushes and pull requests, and fails when a suite fails
- [ ] Every suite passes there, or the ticket's notes name what doesn't run and the user's decision on it
- [ ] A deliberately failing case turns a run red, tried once
- [ ] The workflow doc says what CI runs
- [ ] A run on GitHub has passed. This needs a push, which needs the user's approval: until then leave this box unticked and set `Status: ready-for-human`
