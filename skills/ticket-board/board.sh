#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes nothing. Run from the
# repo root.
#   board.sh [--all] [feature]
# Every directory under .scratch/ with tickets in issues/, a spec.md or a map.md
# is a feature, listed in name order with its Open tickets in number order (or a
# note when it has no tickets yet). --all adds the closed tickets, and a feature
# name limits the board to that feature. Each line is the number, the title,
# then the ticket status, the type (when the ticket has one), blocked or free
# (open tickets only), and the frontier marker, each in brackets.
# Ticket rules (status, blockers, open, frontier) come from lib/tickets.sh.

set -u
. "$(dirname "${BASH_SOURCE[0]}")/../../lib/tickets.sh" || exit 1
export LC_ALL=C

usage() { echo "Usage: board.sh [--all] [feature]" >&2; exit 2; }
all=no; named=no; name=""
for arg in "$@"; do
  case "$arg" in
    --all) all=yes ;;
    -*) usage ;;
    *) [ "$named" = no ] || usage; named=yes; name="${arg%/}" ;;
  esac
done

# Title: the first `# ` heading, without its number prefix (`02: `, `02 - `).
title_of() {
  sed -n 's/^#[[:space:]]\{1,\}//p' "$1" | head -1 | tr -d '\r' | sed 's/^[0-9][0-9]*[[:space:]]*[:.)-]*[[:space:]]*//'
}
# A feature directory's tickets in number order, one path per line.
tickets_of() {
  local f
  for f in "$1"/issues/*.md; do is_ticket "$f" && printf '%s\t%s\n' "$(( 10#$(num_of "$f") ))" "$f"; done | sort -n -k1,1 | cut -f2-
}

# Each feature directory, with its tickets (newline-separated) at the same index.
features=(); feature_tickets=()
for feature in .scratch/*/; do
  feature="${feature%/}"
  tickets="$(tickets_of "$feature")"
  if [ -n "$tickets" ] || [ -f "$feature/spec.md" ] || [ -f "$feature/map.md" ]; then
    features+=("$feature"); feature_tickets+=("$tickets")
  fi
done
if [ "$named" = yes ]; then
  found=""
  for i in "${!features[@]}"; do [ "${features[$i]}" = ".scratch/$name" ] && found="$i"; done
  if [ -z "$found" ]; then
    list=""; for feature in "${features[@]+"${features[@]}"}"; do list="$list${list:+, }$(basename "$feature")"; done
    echo "No feature named '$name' under .scratch/. Known features: ${list:-none}." >&2
    exit 1
  fi
  features=("${features[$found]}"); feature_tickets=("${feature_tickets[$found]}")
fi

open=0; closed=0
for tickets in "${feature_tickets[@]+"${feature_tickets[@]}"}"; do
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if is_open "$f"; then open=$((open + 1)); else closed=$((closed + 1)); fi
  done <<< "$tickets"
done
if [ "$((open + closed))" != 0 ]; then echo "Tickets: $open open, $closed closed"
else echo "No tickets under .scratch/${name:+$name/}."; fi

for i in "${!features[@]}"; do
  feature="${features[$i]}"
  echo
  echo "$(basename "$feature")"
  if [ -z "${feature_tickets[$i]}" ]; then
    if [ -f "$feature/spec.md" ]; then echo "  (spec, no tickets yet)"; else echo "  (map, no tickets yet)"; fi
    continue
  fi
  frontier="$(frontier_of "$feature/issues")"
  nums=(); titles=(); attrs=(); width=0
  while IFS= read -r f; do
    if is_open "$f"; then
      blockers="$(open_blockers_of "$f" | paste -sd, - | sed 's/,/, /g')"
      if [ -n "$blockers" ]; then marker="[blocked by $blockers]"; else marker="[free]"; fi
    else
      [ "$all" = yes ] || continue
      marker=""
    fi
    status="$(status_of "$f")"
    attr="[${status:-unknown}]"
    type="$(field_of Type "$f")"
    [ -n "$type" ] && attr="$attr [type: $type]"
    [ -n "$marker" ] && attr="$attr $marker"
    [ "$f" = "$frontier" ] && attr="$attr [frontier]"
    title="$(title_of "$f")"
    [ "${#title}" -gt "$width" ] && width="${#title}"
    nums+=("$(num_of "$f")"); titles+=("$title"); attrs+=("$attr")
  done <<< "${feature_tickets[$i]}"
  [ "${#nums[@]}" = 0 ] && echo "  (no open tickets)"
  for j in "${!nums[@]}"; do
    printf '  %-3s %-*s  %s\n' "${nums[$j]}" "$width" "${titles[$j]}" "${attrs[$j]}"
  done
done
