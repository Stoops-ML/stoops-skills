---
name: ticket-board
description: Show the Ticket board, every feature's Open tickets with their ticket status, type, whether each is blocked (and by which tickets) or free, and which is the frontier ticket /whats-next would pick, read from the ticket files under .scratch/. Use when the user asks where the work stands, what is left, which tickets are open or blocked, or for the ticket board.
---

# Ticket board

Show the Ticket board (defined in the plugin's `GLOSSARY.md`) for the repo you are in.

1. From the repo root, run `bash ${CLAUDE_PLUGIN_ROOT}/skills/ticket-board/board.sh`. It does all the reading and prints the board; it changes no files.
2. Relay its output to the user verbatim, in a code block, with nothing added.
