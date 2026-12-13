Status: ready-for-agent

# Test speed

## Problem Statement

The full test suite takes about eight minutes on the Windows laptop this plugin is developed on (491 seconds measured on 2026-12-13: drift check 212s, whats-next facts 129s, ticket board 43s, trace check 37s, the other five suites 76s together). `/implement` runs it for every ticket, often more than once, and nothing else can happen while it runs. The test runner runs the suites one after another on purpose, and always runs all of them, even when a ticket touched one script, or only ticket and doc files. Re-running a single slow suite while working on its script is also slow: the drift check suite alone takes over three minutes, because every case pays for process starts (scratch git repos, a script run per case), which are slow on Windows. The times written in the workflow doc are stale (it says "about two minutes" for the drift check). Development of the plugin has slowed to the pace of its tests.

## Solution

The test runner runs suites side by side by default, and can run only the suites that cover the files changed since a given commit. Each suite says in a header which files it covers; a change the runner can't map to any suite runs everything, so a selective run never silently skips a suite it should have run. `/implement` uses the selective run while working a ticket, and the full suite runs once before the review. The three slow suites are rewritten internally (shared fixtures, fewer process starts, cases run in parallel) without changing what any case checks. Budgets are set and written down: under 2 minutes for a selective run, under 5 minutes for the full suite, both on this laptop. The runner warns, but does not fail, when a run goes over its budget.

## User Stories

1. As a developer, I want the full suite to finish in under five minutes, so that a pre-review run doesn't stall my work.
2. As a developer, I want the run while working a ticket to finish in under two minutes, so that I can iterate on a change.
3. As a developer, I want the test runner to run suites side by side by default, so that a full run takes about as long as its slowest suite.
4. As a developer, I want a serial mode in the test runner, so that I can measure each suite's own time without the others skewing it.
5. As a developer, I want to run only the suites that cover the files changed since a commit, so that a ticket that touches one script doesn't pay for every suite.
6. As a developer, I want the selective run to count uncommitted and untracked files as changed, so that I can run it before committing.
7. As a developer, I want the runner with no arguments to run every suite, so that the full run stays the default and needs no flag.
8. As a developer, I want each suite to declare the files it covers next to its own code, so that the map from files to suites is maintained where the suite is.
9. As a developer, I want a change to a suite itself to always select that suite, so that editing a test runs it.
10. As a developer, I want a change to the runner to select every suite, so that a broken runner can't hide behind a selective run.
11. As a developer, I want a changed file that no suite covers to run the full suite, so that a gap in the map costs time, never coverage.
12. As a developer, I want changes to tickets, specs, ADRs, agent docs, the glossary, the coding standards, CLAUDE.md and the plugin manifest to select no suite, so that every ticket's own ticket-file edit doesn't force a full run.
13. As a developer, I want the fastest suites to run on every selective run, so that a run is never empty and the cheapest checks always happen.
14. As a developer, I want the runner to fail with an error when a suite's coverage pattern matches no tracked file, so that a renamed script doesn't quietly stop its suite from being selected.
15. As a developer, I want a test that every coverage pattern in the repo matches a tracked file, so that a stale header is caught by the suite, not only when someone runs a selective run.
16. As a developer, I want an unknown or invalid commit given to the selective run to be an error, so that a typo doesn't run nothing and report success.
17. As a developer, I want the runner to say which suites it selected and why the rest were skipped, so that I can trust a short run.
18. As a developer, I want the summary to list suites in a fixed order with each one's result, last line and time, so that parallel runs read the same as serial ones.
19. As a developer, I want a failing suite's FAIL lines printed after the summary, as now, so that failures are easy to find.
20. As a developer, I want the runner's exit code to be non-zero when any selected suite fails, so that the agent and scripts can rely on it.
21. As a developer, I want a warning when a run goes over its budget, so that a slowdown is noticed without failing a run on a noisy machine.
22. As a developer, I want the selective run's budget and the full run's budget to be different, so that each warning means something.
23. As a developer, I want the drift check suite to run its cases in parallel, so that re-running it while working on the drift check hook is fast.
24. As a developer, I want the whats-next facts suite to run its cases in parallel, so that working on one fact doesn't take minutes.
25. As a developer, I want the ticket board suite to run its cases in parallel, so that working on the board script is fast.
26. As a developer, I want cases that need the same starting repo to share one built fixture, so that each case doesn't rebuild it with many process starts.
27. As a developer, I want a parallel suite's output printed in case order, so that its output reads the same as a serial run.
28. As a developer, I want a switch that runs a rewritten suite's cases one at a time, so that I can debug a case that hangs or interferes.
29. As a developer, I want parallel cases capped at the machine's CPU count, so that a parallel run doesn't thrash the laptop.
30. As a developer, I want the existing case-name filters to keep working on the rewritten suites, so that my habits and the docs stay valid.
31. As a developer, I want every rewritten suite to keep the same case names and pass/fail behaviour, so that the rewrite changes speed, not what is checked.
32. As a developer, I want each rewrite checked by breaking its script on purpose and seeing its cases fail, so that a shared fixture hasn't turned a case into one that always passes.
33. As a developer, I want the pre-commit hook's smoke cases to keep running as they do, so that this work doesn't change what guards a commit.
34. As a developer, I want the workflow doc to tell `/implement` to use the selective run while working and the full run before review, so that agents follow the faster loop.
35. As a developer, I want the workflow doc to record the budgets and each suite's measured time, so that the numbers I read are current.
36. As a developer, I want each rewrite ticket to record its suite's time before and after, so that the gain from each one is visible.
37. As a developer, I want the scripts under test left unchanged by this work, so that every speed change is safe to measure and needs no requirements change.

## Implementation Decisions

- **Two modules change**: the test runner, and the three slow suites (drift check, whats-next facts, ticket board). The workflow doc is updated to match. No script under test changes: the drift check hook, `facts.sh`, the board script, the trace and requirements checks, and the pre-commit hook all stay as they are. If profiling shows a script under test is the bottleneck, that is a separate ticket with its own requirements-first step.
- **Runner interface**:
  - No arguments: every suite, side by side.
  - `--serial`: one suite at a time, as today. It combines with `--since`.
  - `--since <ref>`: only the selected suites. The changed set is `<ref>` against the working tree, plus untracked files that aren't ignored. A ref git can't resolve is an error with a non-zero exit, and no suite runs.
- **Coverage header**: each suite declares the paths it covers in a `# Covers:` header line, as git pathspec globs relative to the repo root. A suite whose header says it always runs (the fast suites, requirements check and syntax check) runs on every selective run. Each suite's own file is covered implicitly. A change to the runner selects every suite.
- **Selection rule**, applied to each changed file in turn:
  1. A file on the ignore list selects nothing. The list is `.scratch/`, `docs/`, `GLOSSARY.md`, `CODING_STANDARDS.md`, `CLAUDE.md` and `.claude-plugin/plugin.json`, kept in the runner.
  2. Otherwise, it selects every suite whose header matches it.
  3. If no header matches it, it selects every suite.
- **Stale header**: when any suite's coverage pattern matches no tracked file, the runner exits with an error naming the suite and the pattern, before running anything. This check runs on a selective run. A full run doesn't need the headers.
- **Output**: the runner prints the suites it selected (and, on a selective run, the changed files that caused a full run, if any). It prints a progress line as each suite ends, then the summary in alphabetical suite order with each suite's result, time and last line, then each failing suite's FAIL lines. The exit code is non-zero when any suite fails. Each parallel suite's output goes to its own file, so suites never interleave.
- **Budgets**: 120 seconds for a selective run, 300 seconds for a full run. A `--since` run that selects every suite (the runner changed, or an unmapped file) is a full run, held to the full budget. A run over its budget prints a warning line after the summary and doesn't change the exit code. The budgets live in the runner and are restated in the workflow doc.
- **Rewritten suites**:
  - Cases that start from the same repo state share a fixture built once per run and copied per case. Each case still works in its own directory, so no case sees another's changes.
  - Cases run as background jobs, at most as many at once as the machine has CPUs. Each case's output is buffered and printed in case order.
  - `SERIAL=1` runs cases one at a time.
  - Case names, case-name filters and the final summary line keep their current form.
- **Smoke cases**: the drift check suite's `smoke:` cases keep their names and still run under the filter the pre-commit hook uses.
- **Order of work**: the runner first, since it is the largest gain and sets the baseline. Then the drift check suite (212s), then the whats-next facts suite (129s), then the ticket board suite (43s).
- **Docs**: the runner ticket rewrites the Tests section of the workflow doc. It covers the runner's flags, the coverage header, the ignore list, the budgets and today's measured times, and changes the `/implement` steps to use `--since <base>` while working and the full run before the review. Each rewrite ticket updates its own suite's line with before and after times.

## Testing Decisions

- A good test here drives a script at its command line and checks what comes out: which suites ran, exit codes, printed lines. It doesn't check how the runner or a suite does its work inside.
- **Runner**: a new suite tests the runner at its command line. Each case builds a throwaway git repo, copies the runner into its tests directory next to stub suites, commits a starting state, changes files, and runs the runner with flags.
  - Each stub records that it ran, sleeps or exits with a code set per case, and carries a `# Covers:` header set per case. The runner finds suites relative to its own location, so a copy runs the stubs, never the real suites. No new seam is needed.
  - The cases cover:
    - selection by header, by a suite's own file and by a runner change;
    - the ignore list;
    - the fail-safe full run for an unmapped file;
    - untracked and uncommitted files;
    - the always-run suites;
    - a bad ref;
    - the stale-header error;
    - parallel versus serial (a fixed summary order; in parallel every stub runs while the others do, and in serial none does, checked by overlap rather than wall-clock time, which is too noisy beside the other suites);
    - the exit code on a failing stub, with its FAIL lines after the summary;
    - the over-budget warning (the budgets lowered for the test through an environment variable).
- **Stale headers in the repo**: one new case in the syntax check suite. Every `# Covers:` pattern in the real suites matches at least one tracked file.
- **Rewritten suites**: each suite is its own regression check. A rewrite passes when:
  - every case name from before the rewrite still appears and passes, both in parallel and with `SERIAL=1`;
  - the case count in the summary line is unchanged;
  - breaking the script under test on purpose makes the affected cases fail. The ticket names the break, for example making the drift check allow every commit.
  
  Per the workflow doc's rule for refactor tickets, each rewrite also names one input the old suite didn't cover and checks it. For example, a case whose fixture copy lacks a file the shared fixture has.
- **Prior art**:
  - The trace check and requirements check suites, which test a script at its command line from a throwaway repo.
  - The ticket performance suite, which runs scripts under a `PATH` shim and is the model for stubbing commands.
  - The drift check suite's case-name filter, which the parallel runner of cases must keep.

## Out of Scope

- Speeding up the pre-commit hook. It keeps running the syntax check, the templates suite and the drift check `smoke:` cases as now.
- Changing any script under test, including the drift check hook, `facts.sh` and the board script. A slow script becomes a separate ticket.
- A test that fails when a run exceeds its budget. Wall-clock times are too noisy on a laptop.
- CI. The suites run locally only, and this spec adds no CI.
- Changing what any case checks, or merging, splitting or renaming cases.
- Trials of skills in scratch repos (`conform-trial-setup.sh` and the other trial scripts). They aren't part of the test suite.

## Further Notes

- The baseline was measured on 2026-12-13 with the serial runner on this laptop. Every suite passed: drift check 212s (197 cases), whats-next facts 129s, ticket board 43s (77 cases), trace check 37s, templates 20s, ticket performance 18s, hook try 17s, syntax check 9s, requirements check 6s.
- Running suites in parallel alone gives a full run of about 3.5 minutes, set by the drift check suite. That meets the 5-minute budget. The 2-minute budget for a selective run depends on the drift check not being selected, or on its rewrite.
- The ticket performance suite counts process starts under a `PATH` shim. Running it beside other suites doesn't change its counts, because each suite has its own environment. If its 25-second runtime turns out to be timing-sensitive under load, run it serially and note that in its ticket.
- No glossary term or ADR comes from this spec: test tooling isn't part of the plugin's domain, and every decision here is easy to reverse.
