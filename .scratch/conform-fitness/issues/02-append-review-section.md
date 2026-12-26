# 02: Existing coding standards get the review section

**What to build:** A repo that already has `CODING_STANDARDS.md` no longer ends up without requirements review rules. Install and upgrade show the `## Requirements` section and append it on a yes. Spec: `../spec.md` (stories 16, 17).

**Blocked by:** 01 (Review stops flagging `/conform`'s own output).

**Status:** ready-for-agent

- [ ] Install, on a file with no `## Requirements` section, shows the text and appends it only on a yes, leaving the rest of the file unchanged
- [ ] Upgrade does the same for a repo whose file lacks the section
- [ ] After a no, drafting checks requirements against the plugin's copy of the text
- [ ] The trial fixture can start with an existing `CODING_STANDARDS.md`, and a trial covers both answers
