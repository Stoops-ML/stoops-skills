# 02: Existing coding standards get the review section

**What to build:** A repo that already has `CODING_STANDARDS.md` no longer ends up without requirements review rules. Install and upgrade show the `## Requirements` section and append it on a yes. Spec: `../spec.md` (stories 16, 17).

**Blocked by:** 01 (Review stops flagging `/conform`'s own output).

**Status:** ready-for-agent

- [x] Install, on a file with no `## Requirements` section, shows the text and appends it only on a yes, leaving the rest of the file unchanged
- [x] Upgrade does the same for a repo whose file lacks the section
- [x] After a no, drafting checks requirements against the plugin's copy of the text
- [x] The trial fixture can start with an existing `CODING_STANDARDS.md`, and a trial covers both answers

## Trial notes

- The format version stays v13 (unreleased, see ticket 03's notes).
- On upgrade, a repo with no `CODING_STANDARDS.md` at all is asked too, and the file is created on a yes. The offer is made only by an install or a version upgrade, not by a re-run at an equal version.
- `conform-trial-setup.sh --standards` starts the repo with its own `CODING_STANDARDS.md`; `conform-trial-check.sh <repo> --standards <before> <yes|no>` checks the result.
- Trials, 2026-12-27, in `../stoops-trial-fitness-02-a` to `-d`, `conform` followed by hand by a script doing the skill's writes, with the answer given to the script (so the showing and asking themselves were not observed): install yes (a) and no (b), upgrade from v1 yes (c) and no (d). The check passed for all four and failed when given the wrong answer. After the no in b, `aut` was drafted against the plugin's copy of the review text and `conform-trial-check.sh`'s Area checks passed.
