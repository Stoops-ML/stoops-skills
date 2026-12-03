#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes nothing. Run from the
# repo root.
#   board.sh [--all] [feature]
# Every directory under .scratch/ with tickets in issues/, a spec.md or a map.md
# is a feature, listed in name order with its Open tickets in number order (or a
# note when it has no tickets yet); --all adds the closed
# ones, and a feature name limits the board to that feature. Each line is the
# number, the title, then the ticket status, the type (when the ticket has
# one), blocked or free, and the frontier marker, each in brackets.
# Ticket rules (status, blockers, open, frontier) come from lib/tickets.sh.

set -u
. "$(dirname "${BASH_SOURCE[0]}")/../../lib/tickets.sh" || exit 1
export LC_ALL=C

usage() { echo "Usage: board.sh [--all] [feature]" >&2; exit 2; }
all=no; only=""
for arg in "$@"; do
  case "$arg" in
    --all) all=yes ;;
    -*) usage ;;
    *) [ -z "$only" ] || usage; only="$arg" ;;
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

features=()
for feature in .scratch/*/; do
  feature="${feature%/}"
  if [ -n "$(tickets_of "$feature")" ] || [ -f "$feature/spec.md" ] || [ -f "$feature/map.md" ]; then
    features+=("$feature")
  fi
done
if [ -n "$only" ]; then
  known=(); for feature in "${features[@]+"${features[@]}"}"; do known+=("$(basename "$feature")"); done
  if ! printf '%s\n' "${known[@]+"${known[@]}"}" | grep -qxF -- "$only"; then
    list="$(printf '%s\n' "${known[@]+"${known[@]}"}" | paste -sd, - | sed 's/,/, /g')"
    echo "No feature named '$only' under .scratch/. Known features: ${list:-none}." >&2
    exit 1
  fi
  features=(".scratch/$only")
fi

open=0; closed=0
for feature in "${features[@]+"${features[@]}"}"; do
  for f in "$feature"/issues/*.md; do
    is_ticket "$f" || continue
    if is_open "$f"; then open=$((open + 1)); else closed=$((closed + 1)); fi
  done
done
if [ "$((open + closed))" != 0 ]; then echo "Tickets: $open open, $closed closed"
else echo "No tickets under .scratch/${only:+$only/}."; fi

for feature in "${features[@]+"${features[@]}"}"; do
  echo
  echo "$(basename "$feature")"
  if [ -z "$(tickets_of "$feature")" ]; then
    if [ -f "$feature/spec.md" ]; then echo "  (spec, no tickets yet)"; else echo "  (map, no tickets yet)"; fi
    continue
  fi
  frontier="$(frontier_of "$feature/issues")"
  nums=(); titles=(); attrs=(); width=0
  while IFS= read -r f; do
    [ "$all" = yes ] || is_open "$f" || continue
    status="$(status_of "$f")"
    attr="[${status:-unknown}]"
    type="$(field_of Type "$f")"
    [ -n "$type" ] && attr="$attr [type: $type]"
    blockers="$(open_blockers_of "$f" | paste -sd, - | sed 's/,/, /g')"
    if [ -n "$blockers" ]; then attr="$attr [blocked by $blockers]"; else attr="$attr [free]"; fi
    [ "$f" = "$frontier" ] && attr="$attr [frontier]"
    title="$(title_of "$f")"
    [ "${#title}" -gt "$width" ] && width="${#title}"
    nums+=("$(num_of "$f")"); titles+=("$title"); attrs+=("$attr")
  done < <(tickets_of "$feature")
  [ "${#nums[@]}" = 0 ] && echo "  (no open tickets)"
  for i in "${!nums[@]}"; do
    printf '  %-3s %-*s  %s\n' "${nums[$i]}" "$width" "${titles[$i]}" "${attrs[$i]}"
  done
done
