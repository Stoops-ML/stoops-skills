#!/usr/bin/env bash
# Prints the repo facts /whats-next needs, one `key=value` per line, and changes
# nothing. Run from the repo root (or pass the repo as the first argument). The
# skill reads these facts; the conversation facts it gathers itself.
#
# Keys:
#   setup                yes|no|no (missing: <signals>)  Matt's setup (references/matt-setup.md)
#   conformed            yes|no                          docs/requirements/README.md exists
#   conform_partial      yes|no                          progress.md has an Area not `reviewed`,
#                                                        or .drift-ignore has pending-area lines
#                                                        (same two tests as skills/conform/rerun.md)
#   conform_retire       pending|drafted|blocked|kept|none
#                                                        State: line of `## Legacy requirements docs`
#                                                        in progress.md; none when the file or the
#                                                        section is missing (the retire step deletes
#                                                        progress.md with the docs, so that reads as
#                                                        none); the states of skills/conform/SKILL.md,
#                                                        step 9 "When to offer". blocked: pending or
#                                                        drafted, and the section's `Blocked by:` line
#                                                        names an open ticket of .scratch/conform/issues/
#   claimed              <ticket files> | none           tickets with Status: claimed
#   dirty                yes|no                          uncommitted changes outside the claimed tickets
#   branch               <name>
#   ahead                <n>                             commits on this branch that main lacks
#   remote               yes|no
#   upstream             <ref> | none                    the upstream main (or master) tracks; none when
#                                                        it tracks nothing or the tracked ref is gone
#   unpushed             <n> | none                      commits on main its upstream lacks (merged
#                                                        locally, not pushed); none when upstream is none
#   specs_without_tickets <features> | none              spec.md present, no tickets
#   frontier             <ticket files, first by number> | none   (tickets of a Spec or loose ticket set,
#                                                        triaged /conform issues included; only Status
#                                                        ready-for-agent or no triage role counts)
#   maps_clear           <efforts> | none                map, no spec, no open tickets
#   maps_frontier        <efforts: first frontier ticket> | none
#   needs_triage         <files> | none                  Status: needs-triage anywhere under .scratch
#   broken_traces        <n> | none | error (<reason>)   findings of lib/trace-check.sh; none when
#                                                        conformed=no or there are none; error with the
#                                                        check's first stderr line when it fails

set -u
# Ticket parsing (see lib/tickets.sh for what it defines), shared
# with the ticket board. Loaded before the cd, while our own path still resolves.
# It reads each file once; process starts are slow on Windows, so the ticket
# facts start none per file (find and sort run once, for the needs-triage scan).
lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../lib" && pwd)" || exit 1
. "$lib/tickets.sh" || exit 1
cd "${1:-.}" || exit 1

list_or_none() { if [ -n "$1" ]; then echo "$1"; else echo none; fi; }

# --- Matt's setup (references/matt-setup.md) ---
missing=""
inst=CLAUDE.md; [ -f CLAUDE.md ] || inst=AGENTS.md
# A line that is `## Agent skills`, ignoring `\r` and trailing whitespace, read with builtins.
found=no; lines=()
[ -f "$inst" ] && mapfile -t lines < "$inst"
for l in "${lines[@]+"${lines[@]}"}"; do
  l="${l//$'\r'/}"; l="${l%"${l##*[![:space:]]}"}"
  [ "$l" = "## Agent skills" ] && { found=yes; break; }
done
[ "$found" = yes ] || missing="instructions section"
[ -f docs/agents/issue-tracker.md ] || missing="${missing:+$missing, }issue tracker doc"
if [ -z "$missing" ]; then echo "setup=yes"; else echo "setup=no (missing: $missing)"; fi

# --- conform state ---
conformed=no; [ -f docs/requirements/README.md ] && conformed=yes
echo "conformed=$conformed"
partial=no
if [ -f .scratch/conform/progress.md ] && tr -d '\r' < .scratch/conform/progress.md | grep -E '^[0-9]+\. ' | grep -vq ' — reviewed$'; then partial=yes; fi
if [ -f docs/requirements/.drift-ignore ] && tr -d '\r' < docs/requirements/.drift-ignore | sed -n '/^# conform: pending areas/,$p' | grep -q '^# [a-z][a-z][a-z]:'; then partial=yes; fi
echo "conform_partial=$partial"
retire=none
if [ -f .scratch/conform/progress.md ]; then
  # Two lines out: the section's State:, then its Blocked by: (empty when it has none).
  { read -r retire; read -r blocked_by; } < <(tr -d '\r' < .scratch/conform/progress.md | awk '
    /^## / { in_s = ($0 ~ /^## Legacy requirements docs[[:space:]]*$/); next }
    in_s && /^State: / && state == "" { sub(/^State: */, ""); sub(/[[:space:]]*$/, ""); state = $0 }
    in_s && /^[*]*Blocked by:/ && !got { sub(/^[*]*Blocked by:/, ""); blocked_by = $0; got = 1 }
    END { print state; print blocked_by }')
  case "$retire" in
    pending|drafted)
      tickets_open_among .scratch/conform/issues "$blocked_by"
      [ "${#tk_open_blockers[@]}" = 0 ] || retire=blocked ;;
    kept) ;;
    *) retire=none ;;
  esac
fi
echo "conform_retire=$retire"

# --- tickets ---
claimed=""
for f in .scratch/*/issues/*.md; do
  [ -f "$f" ] || continue
  ticket_read "$f"
  [ "${TK_STATUS[$f]}" = claimed ] && { claimed="$claimed${claimed:+ }$f"; }
done
echo "claimed=$(list_or_none "$claimed")"
dirty=no
while IFS= read -r line; do
  p="${line:3}"; skip=0
  for c in $claimed; do [ "$p" = "$c" ] && skip=1; done
  [ "$skip" = 0 ] && dirty=yes
done < <(git status --porcelain 2>/dev/null)
echo "dirty=$dirty"

# --- branch ---
branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo none)"
echo "branch=$branch"
base=main; has_base=yes
git rev-parse -q --verify main >/dev/null 2>&1 || { base=master; git rev-parse -q --verify master >/dev/null 2>&1 || has_base=no; }
ahead=0
if [ "$has_base" = yes ]; then ahead="$(git rev-list --count "$base"..HEAD 2>/dev/null || echo 0)"; fi
echo "ahead=$ahead"
if [ -n "$(git remote 2>/dev/null)" ]; then echo "remote=yes"; else echo "remote=no"; fi
upstream="$(git rev-parse -q --abbrev-ref --symbolic-full-name "$base@{upstream}" 2>/dev/null)" || upstream=""
unpushed=none
if [ -n "$upstream" ]; then unpushed="$(git rev-list --count "$upstream..$base" 2>/dev/null)" || { upstream=""; unpushed=none; }; fi
echo "upstream=$(list_or_none "$upstream")"
echo "unpushed=$unpushed"

# --- specs, maps, frontier ---
nospectickets=""; frontier=""; mapsclear=""; mapsfrontier=""
for d in .scratch/*/; do
  d="${d%/}"; feat="${d##*/}"
  # Any *.md entry in issues/ at all (the glob stays unexpanded when there is none).
  has_tickets=no
  for f in "$d"/issues/*.md; do { [ -e "$f" ] || [ -L "$f" ]; } && has_tickets=yes; break; done
  tickets_frontier "$d/issues"; fr="$tk_frontier"
  if [ -f "$d/map.md" ] && [ ! -f "$d/spec.md" ]; then
    anyopen=no
    for f in "${tk_files[@]+"${tk_files[@]}"}"; do ticket_is_open "$f" && anyopen=yes; done
    [ "$anyopen" = no ] && mapsclear="$mapsclear${mapsclear:+ }$feat"
    [ -n "$fr" ] && mapsfrontier="$mapsfrontier${mapsfrontier:+ }$feat: $fr"
    continue
  fi
  if [ -f "$d/spec.md" ] && [ "$has_tickets" = no ]; then nospectickets="$nospectickets${nospectickets:+ }$feat"; fi
  if [ "$has_tickets" = yes ]; then
    [ -n "$fr" ] && frontier="$frontier${frontier:+ }$fr"
  fi
done
echo "specs_without_tickets=$(list_or_none "$nospectickets")"
echo "frontier=$(list_or_none "$frontier")"
echo "maps_clear=$(list_or_none "$mapsclear")"
echo "maps_frontier=$(list_or_none "$mapsfrontier")"

# --- needs-triage issues ---
triage=""
while IFS= read -r f; do
  ticket_read "$f"
  [ "${TK_STATUS[$f]}" = needs-triage ] && triage="$triage${triage:+ }$f"
done < <(find .scratch -name '*.md' 2>/dev/null | sort)
echo "needs_triage=$(list_or_none "$triage")"

# --- broken traces (lib/trace-check.sh) ---
broken_traces=none
if [ "$conformed" = yes ]; then
  trace_err="$(mktemp)" || exit 1
  trace_code=0; trace_out="$(bash "$lib/trace-check.sh" 2>"$trace_err")" || trace_code=$?
  case "$trace_code" in
    0) ;;
    1) broken_traces="$(printf '%s\n' "$trace_out" | grep -c .)" ;;
    *) broken_traces="error ($(tr -d '\r' < "$trace_err" | grep -m1 . || echo "exit $trace_code"))" ;;
  esac
  rm -f "$trace_err"
fi
echo "broken_traces=$broken_traces"
