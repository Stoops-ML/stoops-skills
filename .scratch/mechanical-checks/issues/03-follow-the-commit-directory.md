# 03: The check follows the commit to its directory

Status: ready-for-agent

**What to build:** A commit is checked in the repo it goes to, and the README says what the drift check is and isn't.

**Blocked by:** 02

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] `cd <repo> && git commit`, `pushd`, `Set-Location` and `git -C <dir>` with a literal path are checked in that directory
- [ ] A commit after `cd` into a repo that hasn't adopted the workflow is allowed, also from a conformed session directory
- [ ] `git -C "$PWD"`, `$(pwd)`, `$env:X` and any other directory the hook can't work out are denied with the fix when the session directory is in a conformed repo, and allowed otherwise
- [ ] The README calls the drift check a reminder and lists the limits in the spec's Out of Scope
- [ ] `bash tests/all.sh --since <base>` passes
