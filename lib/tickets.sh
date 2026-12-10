#!/usr/bin/env bash
# Ticket parsing shared by skills/whats-next/facts.sh and the ticket board, so
# the two never disagree about a ticket's status, blockers or the frontier.
# Source it; it defines functions and runs nothing. Each takes a ticket file
# (or, for frontier_of, an issues directory) as a path from the current directory.

# First word of a ticket's `<Name>:` line, with or without bold: field_of Status <file>.
field_of() { sed -n "s/^\**$1:\**[[:space:]]*\([^[:space:]]*\).*/\1/p" "$2" | head -1 | tr -d '\r'; }
status_of() { field_of Status "$1"; }
# Two-digit numbers a ticket is blocked by (text in parentheses is ignored).
blockers_of() {
  sed -n 's/^\**Blocked by:\**//p' "$1" | head -1 | tr -d '\r' | sed 's/([^)]*)//g' | grep -o '[0-9][0-9]*' || true
}
num_of() { basename "$1" | sed 's/^\([0-9][0-9]*\).*/\1/'; }
# A ticket is a file whose name starts with its number; other files in issues/ are not tickets.
is_ticket() { [ -f "$1" ] && case "$(basename "$1")" in [0-9]*) return 0 ;; *) return 1 ;; esac; }
is_open() { case "$(status_of "$1")" in resolved|wontfix) return 1 ;; *) return 0 ;; esac; }
# The blocker numbers of a ticket that are still open, as written on its `Blocked by:` line, one
# per line. A ticket is blocked when this prints anything. A blocker with no ticket in the
# ticket's directory doesn't block.
open_blockers_of() {
  local b g
  for b in $(blockers_of "$1"); do
    for g in "$(dirname "$1")"/*.md; do
      is_ticket "$g" || continue
      [ "$(( 10#$(num_of "$g") ))" = "$(( 10#$b ))" ] || continue
      is_open "$g" && { echo "$b"; break; }
    done
  done
}

# Echo the first frontier ticket of an issues directory: Status is ready-for-agent or carries no
# triage role (a /to-tickets ticket); not resolved, wontfix, claimed, needs-triage, needs-info or
# ready-for-human; every blocker resolved.
frontier_of() {
  local f
  for f in "$1"/*.md; do
    is_ticket "$f" || continue
    case "$(status_of "$f")" in resolved|wontfix|claimed|needs-triage|needs-info|ready-for-human) continue ;; esac
    [ -z "$(open_blockers_of "$f")" ] && { echo "$f"; return; }
  done
}
