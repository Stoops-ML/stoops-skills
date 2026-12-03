#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes no ticket file. Run from
# the repo root.
#   board.sh [--all] [--html] [feature]
# Every directory under .scratch/ with tickets in issues/, a spec.md or a map.md
# is a feature, listed in name order with its Open tickets in number order (or a
# note when it has no tickets yet). --all adds the closed tickets, and a feature
# name limits the board to that feature. Each line is the number, the title,
# then the ticket status, the type (when the ticket has one), blocked or free
# (open tickets only), and the frontier marker, each in brackets.
# --html also writes the same tickets as JSON into a self-contained page at
# .scratch/.status/index.html (rewritten each run, ignored by git through its own
# .gitignore) and prints its path last.
# Ticket rules (status, blockers, open, frontier) come from lib/tickets.sh.

set -u
. "$(dirname "${BASH_SOURCE[0]}")/../../lib/tickets.sh" || exit 1
export LC_ALL=C

usage() { echo "Usage: board.sh [--all] [--html] [feature]" >&2; exit 2; }
all=no; html=no; named=no; name=""
for arg in "$@"; do
  case "$arg" in
    --all) all=yes ;;
    --html) html=yes ;;
    -*) usage ;;
    *) [ "$named" = no ] || usage; named=yes; name="${arg%/}" ;;
  esac
done

# Title: the first `# ` heading, without its number prefix (`02: `, `02 - `).
title_of() {
  sed -n 's/^#[[:space:]]\{1,\}//p' "$1" | head -1 | tr -d '\r' | sed 's/^[0-9][0-9]*[[:space:]]*[:.)-]*[[:space:]]*//'
}
# A JSON string, or null for an empty one. `<`, `>` and `&` are escaped so the
# data can't close the page's <script> element; other control characters are dropped.
json_str() {
  [ -n "$1" ] || { printf null; return; }
  printf '"%s"' "$(printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/</\\u003c/g' -e 's/>/\\u003e/g' -e 's/&/\\u0026/g' -e 's/\t/\\t/g' | tr -d '\000-\037')"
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

# With --html, the same features and tickets as JSON objects, comma-separated.
features_json=""; tickets_json=""
for i in "${!features[@]}"; do
  feature="${features[$i]}"
  echo
  echo "$(basename "$feature")"
  note=""
  if [ -z "${feature_tickets[$i]}" ]; then
    if [ -f "$feature/spec.md" ]; then note="spec, no tickets yet"; else note="map, no tickets yet"; fi
    echo "  ($note)"
  fi
  [ "$html" = yes ] && features_json="$features_json${features_json:+,}{\"name\":$(json_str "$(basename "$feature")"),\"note\":$(json_str "$note")}"
  [ -z "${feature_tickets[$i]}" ] && continue
  frontier="$(frontier_of "$feature/issues")"
  nums=(); titles=(); attrs=(); width=0
  while IFS= read -r f; do
    blockers=""
    if is_open "$f"; then
      open_json=true
      blockers="$(open_blockers_of "$f" | paste -sd, - | sed 's/,/, /g')"
      if [ -n "$blockers" ]; then marker="[blocked by $blockers]"; else marker="[free]"; fi
    else
      [ "$all" = yes ] || continue
      open_json=false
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
    if [ "$html" = yes ]; then
      blocked_json=""
      for b in ${blockers//,/ }; do blocked_json="$blocked_json${blocked_json:+,}\"$b\""; done
      if [ "$f" = "$frontier" ]; then frontier_json=true; else frontier_json=false; fi
      tickets_json="$tickets_json${tickets_json:+,}{\"feature\":$(json_str "$(basename "$feature")"),\"number\":\"$(num_of "$f")\",\"title\":$(json_str "$title"),\"status\":$(json_str "${status:-unknown}"),\"type\":$(json_str "$type"),\"open\":$open_json,\"blockedBy\":[$blocked_json],\"frontier\":$frontier_json}"
    fi
  done <<< "${feature_tickets[$i]}"
  [ "${#nums[@]}" = 0 ] && echo "  (no open tickets)"
  for j in "${!nums[@]}"; do
    printf '  %-3s %-*s  %s\n' "${nums[$j]}" "$width" "${titles[$j]}" "${attrs[$j]}"
  done
done

# The page: page.html with its @@DATA@@ line replaced by the JSON and
# @@GENERATED@@ by the time. Its directory ignores itself, so a run never
# dirties the tree in any repo.
[ "$html" = yes ] || exit 0
page=.scratch/.status/index.html
mkdir -p .scratch/.status || exit 1
printf '*\n' > .scratch/.status/.gitignore || exit 1
generated="$(date -u '+%Y-%m-%d %H:%M UTC')"
data="{\"all\":$([ "$all" = yes ] && echo true || echo false),\"features\":[$features_json],\"counts\":{\"open\":$open,\"closed\":$closed},\"tickets\":[$tickets_json]}"
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  if [ "$line" = "@@DATA@@" ]; then printf '%s\n' "$data"; else printf '%s\n' "${line//@@GENERATED@@/$generated}"; fi
done < "$(dirname "${BASH_SOURCE[0]}")/page.html" > "$page" || exit 1
echo
echo "Page: $(cd .scratch/.status && { pwd -W 2>/dev/null || pwd; })/index.html"
