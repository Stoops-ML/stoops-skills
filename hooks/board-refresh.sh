#!/usr/bin/env bash
# Keeps the Ticket board's page up to date: a background (`async`) hook that runs
# after each tool that can change files, when the user sends a prompt and when
# Claude finishes a turn, and rewrites the page when the tickets have changed.
#
# Active only in a repo (or worktree) that has a page, written by /ticket-board
# --html; deleting the page turns it off. The repo is found from the `cwd` in the
# event's JSON on stdin, not from the directory the hook runs in.
#
# Only the board script writes the page or knows what is in it. It sets the page's
# modification time to the moment it began reading, so anything under .scratch/
# that changed after that moment may not be on the page yet.
#
# Always silent, and always exits 0: text from a prompt hook would go into Claude's
# context, and a board that is behind must never disturb the work.
# It runs often, and process starts are slow on Windows, so it starts none when there
# is no page and one when nothing has changed.

exec >/dev/null 2>&1
trap 'exit 0' EXIT
board="${BASH_SOURCE[0]%/*}/../skills/ticket-board/board.sh"   # hooks.json gives an absolute path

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
page=.scratch/.status/index.html
[ -f "$page" ] || exit

# Directories count too: they change when a file in them is added, renamed or deleted. This
# compares the time of the last change of any kind (ctime), since a file copied over another
# can bring an old modification time with it. Three levels reach a feature's issues/*.md.
changed="$(find -L .scratch -maxdepth 3 -path .scratch/.status -prune -o \( -type d -o -name '*.md' \) -cnewer "$page" -print)"
[ -z "$changed" ] || bash --noprofile --norc "$board" --html --no-open </dev/null
