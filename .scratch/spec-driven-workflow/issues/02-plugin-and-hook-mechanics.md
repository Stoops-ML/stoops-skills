# 02: Claude Code plugin and hook mechanics

Type: research
Status: open
Blocked by: None

## Question

What do the official Claude Code docs say about the following?

- Packaging skills and hooks together in a plugin (directory layout, `plugin.json`, how hooks are declared in a plugin).
- A `PreToolUse` hook that matches a Bash `git commit`: how it reads the command, how it can inspect staged files (`git diff --cached --name-only`) and the commit message (inline `-m`, `-F`, or editor), and how it blocks with a message Claude sees.
- Whether a plugin can declare a dependency on another plugin (mattpocock-skills), or only document it.
- Whether a skill can be both user-invocable and model-invocable, and how `disable-model-invocation` affects that.
- Windows behaviour (this machine runs Git Bash and PowerShell), e.g. which shell runs hook commands.
