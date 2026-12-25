# The drift check is a reminder, not a gate

The drift check is there to catch Claude's honest mistakes: an ordinary commit that changes behaviour and forgets the Requirements. It is not built to stop a command written to get past it, such as `bash -c 'git commit …'`, a commit run through `env` or `timeout`, or a git alias. It reads the shell command before it runs, so it can never see every way of reaching `git commit`, and the trailer it accepts is Claude's own statement anyway. `/code-review` is the backstop.

This does not relax what happens to a commit the check does recognise: there it still fails closed. A form that ordinary work produces and that the check gets wrong, in either direction, is a defect. A workaround that ordinary work doesn't produce is a documented limit.

## Considered Options

- **A gate that resists workarounds**: each new shell form is another case in the parser, ordinary commits get refused when the parser is unsure, and the trailer still lets through whatever Claude asserts.
