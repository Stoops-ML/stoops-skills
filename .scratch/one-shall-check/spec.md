Status: ready-for-agent

# One "shall" per requirement, checked mechanically

GitHub issue: https://github.com/Stoops-ML/stoops-skills/issues/9

## Problem Statement

"One shall per requirement" is stated in `templates/requirements-readme.md`, `templates/claude-md-section.md` (rule 2) and `skills/conform/draft-area.md` (Draft and Check), and checked again in step 5 of `templates/coding-standards-requirements.md`. Every one of them relies on the agent's judgement, and the rule slips. In one repo using the plugin, four reviewed requirements had two "shall"s, each one having passed `/conform`'s Check and the user's review. The second "shall" is usually a second behaviour joined on with "and":

> The parser shall not mutate its inputs and shall have no side effects other than logging.

Counting a word is mechanical, so a script should do it.

## Diagnosis

The four places that state the rule all leave the count to the agent, which reads the statement as meaning rather than counting words, so a compound sentence passes. A throwaway counter (whole-word, case-insensitive count of "shall" between the `### req-…` heading and `- Status:`) run on a fixture area file flagged the issue's example sentence and a wrapped `SHALL … Shall` statement. It correctly ignored a retired heading, "shall" in attribute lines and in the scope paragraph, and "marshall". So the count is cheap and exact enough to replace the agent's judgement.

The issue says the drift check "already parses staged area files". It doesn't: it matches staged file *names* under `docs/requirements/` and, for the `restored` trailer, greps `HEAD`. Reading staged area-file content is new work for the hook.

## Solution

A requirements check script, shared by the hook and the skills, that reports every requirement whose Statement has more than one whole-word "shall". `/conform`'s Check runs it on the draft. The drift check denies a commit when a requirement the commit adds, or whose Statement it changes, has more than one "shall". Requirements that already break the rule and that the commit doesn't touch are left alone, so they don't block unrelated edits to their file.

## User Stories

1. As a reviewer of a `/conform` draft, I want two-"shall" requirements caught before the draft is shown to me, so that I'm not the only check.
2. As a developer, I want a commit that adds or rewrites a requirement with two "shall"s denied with a message naming the file and ID, so that the requirement is split before it lands, whichever skill wrote it (`/to-spec`, `/implement`, `/conform`).
3. As a developer in a repo that already has two-"shall" requirements, I want commits that don't touch those statements to go through, so that old violations don't block unrelated work.
4. As a plugin maintainer, I want one implementation of the count, so that the hook and `/conform` can never disagree.
5. As a plugin maintainer, I want the script to be able to take more kinds of finding later (the trace check in #8), so that we end up with one requirements check, not several.

## Implementation Decisions

- **Statement** (glossary): the text of a requirement between its `### req-…` heading and its first attribute line. Retired requirements (`### ~~req-…`) have no Statement to check.
- **The count**: whole-word, case-insensitive matches of `shall` in the Statement, across lines. `shall not` counts once. "marshall" and "shallow" don't count.
- **Script**: `lib/req-check.sh`, in `lib/` because both the hook and `/conform` use it. Runtime limits are the drift check's (bash, git, coreutils, perl). Input: area-file paths. Output: one line per finding, `<file>: <req-id>: <n> "shall"s`, and exit 1 when there is any finding, 0 when none, 2 on any error (unreadable file, a `### req-` heading it can't parse). Kept to this one kind of finding; #8 can add its own lines later. A `--statements` mode prints each live Statement (file, ID, text, NUL-terminated) so the hook compares Statements by the same boundaries; it is not a finding (added in ticket 02).
- **Hook**: a new check in `hooks/drift-check.sh`, before the existing "area file changed → allow" exit. For each staged area file, take each requirement whose Statement in the index differs from its Statement at `HEAD` (or that has no Statement at `HEAD`), matched by Requirement ID across all area files so that moving a requirement between files doesn't count as a change. Deny if any of them has more than one "shall". It reads blobs from the index and `HEAD`, not the working tree. It fails closed under `CODING_STANDARDS.md`: an error in the count denies.
- **`/conform` Check**: `draft-area.md` runs the script on the draft in place of the agent's "one shall" count; the agent keeps judging "one behaviour". The script's own exit status decides when this part is done.
- **Review template**: step 5 of `coding-standards-requirements.md` keeps "one behaviour" as judgement and drops the "shall" count. Every commit Claude makes is already checked by the hook, and the template can't call a plugin script: it's installed text in the user's repo, where `${CLAUDE_PLUGIN_ROOT}` isn't expanded. The template is only written when `CODING_STANDARDS.md` doesn't exist, so existing repos keep their copy either way.
- **Rule text**: the README and `claude-md-section.md` rules stay as they are (the rule doesn't change, only how it's enforced), so the format version stays at v5.

## Out of scope

- Judging "one behaviour" in general (a single "shall" joined with "and" or "so that"). Stays with review.
- Rewriting existing requirements. The script only reports.
- A Statement with no "shall". Step 5 of the review template still flags it; the script could add this as a second finding later.
- Running the check in CI.
