# 01: Deny a `restored` trailer naming a requirement retired by its status

**What to build:** A commit whose `Requirements: restored — req-xxx-nnn` trailer names a requirement that has a plain heading and `Status: retired` is denied, with the message a retired (struck-through) requirement already gets. Today it is accepted. A requirement is retired when its heading is struck through or its status says so; any other is active.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A drift check case has a `restored` trailer naming a requirement with a plain heading and `Status: retired`, and asserts the full deny message; it fails before the fix
- [ ] A `restored` trailer naming a struck-through requirement is still denied, and one naming a `proposed`, `approved` or `implemented` requirement still passes
- [ ] Finishing a merge, the other trees are still tried as they are today, and a requirement retired by its status in the staged files doesn't count
- [ ] A commit without a `restored` trailer starts no more processes than before
- [ ] `bash tests/all.sh --since <base>` passes
