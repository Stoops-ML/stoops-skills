# 02: Claude Code plugin and hook mechanics

Type: research
Status: resolved
Blocked by: None

## Question

What do the official Claude Code docs say about the following?

- Packaging skills and hooks together in a plugin (directory layout, `plugin.json`, how hooks are declared in a plugin).
- A `PreToolUse` hook that matches a Bash `git commit`: how it reads the command, how it can inspect staged files (`git diff --cached --name-only`) and the commit message (inline `-m`, `-F`, or editor), and how it blocks with a message Claude sees.
- Whether a plugin can declare a dependency on another plugin (mattpocock-skills), or only document it.
- Whether a skill can be both user-invocable and model-invocable, and how `disable-model-invocation` affects that.
- Windows behaviour (this machine runs Git Bash and PowerShell), e.g. which shell runs hook commands.

## Answer

Full findings: branch `research/plugin-hook-mechanics` (commit f5cadc6), file `.scratch/spec-driven-workflow/research/02-plugin-and-hook-mechanics.md`.

Drift-check hook:
- Fails open: a crash or timeout lets the commit through unless `onFailure: "block"` is set (Claude Code v2.1.295 or later). Default timeout 600s.
- Language: node, python and jq are all missing on this machine (python is only the Store alias). Recommended: a bash script that parses JSON with the `perl` and `JSON::PP` that ship with Git Bash.
- Matcher must be `Bash|PowerShell`. The `if` filter is best-effort, so the script parses `tool_input.command` itself.
- Staged files are incomplete at PreToolUse time: in `git add … && git commit`, `commit -a` and `commit <paths>`, nothing has been staged when the hook runs.
- The editor-case message can't be read at PreToolUse time. Claude's Bash tool sets `GIT_EDITOR=true`, so the hook should deny commits with no `-m`, `-F`, `-C` or `--no-edit` that aren't amends.

Packaging:
- Depending on mattpocock-skills (marketplace `claude-plugins-official`) needs our marketplace.json to list `allowCrossMarketplaceDependenciesOn`. Without it the install completes but our plugin fails to load.
- Matt's workflow skills are user-only (`disable-model-invocation: true`).

Correction to charting: "node is the fallback" is wrong on this machine; the hook should be bash plus perl, or require a runtime to be installed (a decision for "Drift check rules").
