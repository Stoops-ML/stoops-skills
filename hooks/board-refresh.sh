#!/usr/bin/env bash
# Keeps the Ticket board's page up to date: a background (`async`) hook that runs
# after each tool that can change files, when the user sends a prompt and when
# Claude finishes a turn, and rewrites the page when the tickets have changed.
#
# Active only in a repo (or worktree) that has a page, written by /ticket-board
# --html; deleting the page turns it off. The repo is found from the `cwd` in the
# event's JSON on stdin, not from the directory the hook runs in.
#
# Always silent, and always exits 0: text from a prompt hook would go into Claude's
# context, and a board that is behind must never disturb the work.
# It runs often, and process starts are slow on Windows, so it starts none when there
# is no page and one when nothing has changed. A second, git, is started only when a
# folder that could hold a new Component has changed.
#
# What counts as changed and how the page is rewritten are in lib/board-rewrite.sh.
# One rewrite at a time per repo: a run that finds one going stops, and the run that is
# rewriting looks again once it has let go, so a change made meanwhile isn't lost.

exec >/dev/null 2>&1
trap 'exit 0' EXIT
. "${BASH_SOURCE[0]%/*}/../lib/board-rewrite.sh" || exit   # hooks.json gives an absolute path

# The event's own cwd: a `"cwd"` inside one of its strings has its quotes escaped.
# Read by size, since bash reads a pipe byte by byte up to a delimiter: 11 s for a 1 MB event.
IFS= read -r -N 10000000 event
cwd='^[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)+)"'
[[ ${event#*\"cwd\"} =~ $cwd ]] || exit
printf -v dir %b "${BASH_REMATCH[1]}"   # undoes the JSON escapes Claude Code writes: not `\/`, which it doesn't
cd -P -- "$dir" || exit

# The nearest directory up from there with a .git, which is a file in a worktree.
root="${PWD%/}"
until [ -e "$root/.git" ]; do
  [ -n "$root" ] || exit
  root="${root%/*}"
done
cd "$root/" || exit
[ -f "$page" ] || exit

# It looks again only after letting go: a change whose own run stopped at the claim was made
# before that, so this sees it. At most 5 rewrites, so that changes that keep coming can't
# keep one run going for ever; the next event carries on. After a failure the next event
# tries again too.
# A rewrite says when something changed while it ran, so only the first look is a process of its own.
changed || exit
for ((n = 0; n < 5; n++)); do
  rewrite; [ "$?" = "$rewrite_again" ] || break
done
