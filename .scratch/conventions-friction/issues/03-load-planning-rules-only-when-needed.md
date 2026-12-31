# 03: Load the spec, ticket and new-Area rules only when needed

**What to build:** In a conformed repo, the rules that only some sessions need are read when they are needed, not in every session. `/conform` installs them as a doc of their own, and the `CLAUDE.md` section keeps a pointer that names the three occasions for reading it: writing a Spec, writing tickets, and proposing an Area.

| Rule today | Where it goes |
|---|---|
| 2, what `/to-spec` writes | the doc |
| 3, a ticket's first acceptance criterion | the doc |
| 6, proposing and creating an Area | the doc |
| 6, keeping the `Paths` cells current when code moves | stays in `CLAUDE.md`: `/implement` needs it, and the drift check denies a commit that breaks it |
| 1, 4, 5, 7 | stay in `CLAUDE.md` |

**Why:** the section is loaded in every session of every conformed repo. In TAVAI it is most of a `CLAUDE.md` of about 1,750 words, and an `/implement` session uses none of rules 2 and 3.

**The risk:** `/to-spec` and `/to-tickets` know nothing of these rules but what the loaded instructions tell them. A pointer that isn't followed loses the requirements from a Spec without any error, so the trial decides whether this ships.

**Blocked by:** 02 (Let a repo's own rule say when a ticket is resolved, which rewrites the same installed section and bumps the same format version)

**Status:** ready-for-agent

- [ ] The moved rules keep their meaning, and each is stated in one place only
- [ ] The pointer names each of the three occasions, and is worded as something to do before writing, not as further reading
- [ ] A first `/conform` installs the doc; a re-run on a repo at the previous format version installs it and replaces the section in the same commit; later re-runs refresh it whole, as they do the section
- [ ] The rules that stay keep their numbers, or every place that cites a rule by number is updated: the templates, the `/conform` skill, the README and the tests
- [ ] The drift check still treats the new doc as exempt, and doesn't take it for an area file
- [ ] The format version is bumped everywhere it is recorded, with the frozen fixtures the upgrade tests need
- [ ] `tests/templates.test.sh`, `tests/trace-check.test.sh` and the `/conform` trial checks pass
- [ ] Trial, in a scratch repo conformed with this change: `/to-spec` writes *proposed* requirements, a `## Requirements changes` section and a stories file; `/to-tickets` gives each ticket the requirements-first criterion; and work that fits no Area proposes one and waits for approval. None of the prompts mentions the rules. Needs the user's approval for a nested session: if it can't be run, leave this box unticked, set `Status: ready-for-human` and write down the exact trial
- [ ] If the trial shows a rule being missed after the pointer has been reworded, that rule goes back into `CLAUDE.md`, and the ticket records it
