---
name: ticket-board
description: Show the Ticket board, every feature's Open tickets with their ticket status, type, whether each is blocked (and by which tickets) or free, and which is the frontier ticket to work next, read from the ticket files under .scratch/. Takes --all to add resolved and wontfix tickets to the printed board, --html to also write every ticket, open and closed, as a self-contained HTML page and open it in the browser (--no-open writes it without opening it), and a feature name to print only that feature and start the page on it. It covers every Component of a monorepo too, whose features are named `<component>/<feature>`. Once written, the page is rewritten by the plugin in the background as the tickets change, until the file is deleted. Use when the user asks where the work stands, what is left, which tickets are open or blocked, or for the ticket board.
argument-hint: "[--all] [--html] [--no-open] [feature]"
---

# Ticket board

Show the Ticket board (defined in the plugin's `GLOSSARY.md`) for the repo you are in.

1. From anywhere in the repo, run `bash ${CLAUDE_PLUGIN_ROOT}/skills/ticket-board/board.sh [--all] [--html] [--no-open] [feature]`; it covers the whole repo and writes the page at its root. Pass `--all` when the user gave it or asks for resolved or wontfix tickets to be printed too, `--html` when they gave it or ask for the page (it opens in their browser), `--no-open` when they gave it or ask for the page without opening it, and a name when they named a feature or a Component. Name a Component by its path from the repo root (`apps/web`), a Component's feature as `<component>/<feature>` (`apps/web/login`), and a root feature by its bare name; a bare name shows that feature in every Component that has one. The script does all the reading and prints the board, or the known features when the name matches none; with `--html` its last line is `Page: <path>`, the page it wrote. It changes no ticket file. A blocker marked `(broken)` names no ticket and keeps its ticket blocked until the `Blocked by:` line is corrected: each entry there is a number (a ticket of the same feature) or a ticket file's path from the repo root.
2. Relay its output to the user verbatim, in a code block. When it ends with a `Page:` line, give that path after the block as a link the user can open; add nothing else.
