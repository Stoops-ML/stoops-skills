#!/usr/bin/env bash
# Ticket parsing shared by skills/whats-next/facts.sh and the ticket board, so
# the two never disagree about a ticket's status, blockers or the frontier.
# Source it; it defines functions and runs nothing. Each takes a ticket file
# (or, for frontier_of, an issues directory) as a path from the current directory.

# Status of a ticket file: first `Status:` line, with or without bold.
status_of() { sed -n 's/^\**Status:\**[[:space:]]*\([^[:space:]]*\).*/\1/p' "$1" | head -1 | tr -d '\r'; }
# Two-digit numbers a ticket is blocked by (text in parentheses is ignored).
blockers_of() {
  sed -n 's/^\**Blocked by:\**//p' "$1" | head -1 | tr -d '\r' | sed 's/([^)]*)//g' | grep -o '[0-9][0-9]*' || true
}
num_of() { basename "$1" | sed 's/^\([0-9][0-9]*\).*/\1/'; }
is_open() { case "$(status_of "$1")" in resolved|wontfix) return 1 ;; *) return 0 ;; esac; }

# Echo the first frontier ticket of an issues directory: Status is ready-for-agent or carries no
# triage role (a /to-tickets ticket); not resolved, wontfix, claimed, needs-triage, needs-info or
# ready-for-human; every blocker resolved.
frontier_of() {
  local dir="$1" f g b st ok
  for f in $(ls "$dir"/*.md 2>/dev/null | sort); do
    st="$(status_of "$f")"
    case "$st" in resolved|wontfix|claimed|needs-triage|needs-info|ready-for-human) continue ;; esac
    ok=1
    for b in $(blockers_of "$f"); do
      for g in "$dir"/*.md; do
        [ "$(( 10#$(num_of "$g") ))" = "$(( 10#$b ))" ] || continue
        case "$(status_of "$g")" in resolved|wontfix) ;; *) ok=0 ;; esac
      done
    done
    [ "$ok" = 1 ] && { echo "$f"; return; }
  done
}
