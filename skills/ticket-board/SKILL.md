---
name: ticket-board
description: Show the Ticket board, every feature's Open tickets with their ticket status, type, whether each is blocked (and by which tickets) or free, and which is the frontier ticket /whats-next would pick, read from the ticket files under .scratch/. Takes --all to add resolved and wontfix tickets, and a feature name to show only that feature. Use when the user asks where the work stands, what is left, which tickets are open or blocked, or for the ticket board.
argument-hint: "[--all] [feature]"
---

# Ticket board

Show the Ticket board (defined in the plugin's `GLOSSARY.md`) for the repo you are in.

1. From the repo root, run `bash ${CLAUDE_PLUGIN_ROOT}/skills/ticket-board/board.sh [--all] [feature]`. Pass `--all` when the user gave it or asks for resolved or wontfix tickets too, and a feature name (a directory under `.scratch/`) when they named one feature. The script does all the reading and prints the board; it changes no files.
2. Relay its output to the user verbatim, in a code block, with nothing added. When it names no such feature, its output lists the known ones; relay that the same way.
