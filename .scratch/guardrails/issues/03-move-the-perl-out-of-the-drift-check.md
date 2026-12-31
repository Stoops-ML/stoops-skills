# 03: Move the Perl programs out of the drift check

**What to build:** The drift check's embedded Perl programs (the command parser, the trailer check, the Area table reader and the deny writer) live in their own files beside the plugin's other shared scripts, so an agent changing one reads that one. About 730 of the hook's 1517 lines were Perl on 2026-12-31.

A pure move: behaviour, deny messages and the number of processes the hook starts stay as they are. A missing or unreadable program file blocks the commit.

Start after `fix/conventions-friction` has merged, since that branch changes the trailer check.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Each program is in its own file, and the hook holds no embedded Perl program longer than a few lines
- [ ] The full drift check suite passes with no expected message changed
- [ ] A case shows that a missing program file denies the commit, for each file
- [ ] The test suites' `# Covers:` lines include the new files, so a selective run picks them up
