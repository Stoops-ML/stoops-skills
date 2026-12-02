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
#   claimed              <ticket files> | none           tickets with Status: claimed
#   dirty                yes|no                          uncommitted changes outside the claimed tickets
#   branch               <name>
#   ahead                <n>                             commits on this branch that main lacks
#   remote               yes|no
#   specs_without_tickets <features> | none              spec.md present, no tickets
#   frontier             <ticket files, first by number> | none   (tickets of a Spec or loose ticket set,
#                                                        triaged /conform issues included; only Status
#                                                        ready-for-agent or no triage role counts)
#   maps_clear           <efforts> | none                map, no spec, no open tickets
#   maps_frontier        <efforts: first frontier ticket> | none
#   needs_triage         <files> | none                  Status: needs-triage anywhere under .scratch
#   tbd_implemented      <area files> | none             implemented requirement with Verification: ... TBD

set -u
cd "${1:-.}" || exit 1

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
  local dir="$1" f n b st ok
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

list_or_none() { if [ -n "$1" ]; then echo "$1"; else echo none; fi; }

# --- Matt's setup (references/matt-setup.md) ---
missing=""
inst=CLAUDE.md; [ -f CLAUDE.md ] || inst=AGENTS.md
if [ -f "$inst" ] && tr -d '\r' < "$inst" | sed 's/[[:space:]]*$//' | grep -qx '## Agent skills'; then :; else missing="instructions section"; fi
[ -f docs/agents/issue-tracker.md ] || missing="${missing:+$missing, }issue tracker doc"
if [ -z "$missing" ]; then echo "setup=yes"; else echo "setup=no (missing: $missing)"; fi

# --- conform state ---
if [ -f docs/requirements/README.md ]; then echo "conformed=yes"; else echo "conformed=no"; fi
partial=no
if [ -f .scratch/conform/progress.md ] && tr -d '\r' < .scratch/conform/progress.md | grep -E '^[0-9]+\. ' | grep -vq ' — reviewed$'; then partial=yes; fi
if [ -f docs/requirements/.drift-ignore ] && tr -d '\r' < docs/requirements/.drift-ignore | sed -n '/^# conform: pending areas/,$p' | grep -q '^# [a-z][a-z][a-z]:'; then partial=yes; fi
echo "conform_partial=$partial"

# --- tickets ---
claimed=""
for f in .scratch/*/issues/*.md; do
  [ -f "$f" ] || continue
  [ "$(status_of "$f")" = claimed ] && { claimed="$claimed${claimed:+ }$f"; }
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
base=main; git rev-parse -q --verify main >/dev/null 2>&1 || base=master
ahead=0
if git rev-parse -q --verify "$base" >/dev/null 2>&1; then ahead="$(git rev-list --count "$base"..HEAD 2>/dev/null || echo 0)"; fi
echo "ahead=$ahead"
if [ -n "$(git remote 2>/dev/null)" ]; then echo "remote=yes"; else echo "remote=no"; fi

# --- specs, maps, frontier ---
nospectickets=""; frontier=""; mapsclear=""; mapsfrontier=""
for d in .scratch/*/; do
  d="${d%/}"; feat="$(basename "$d")"
  has_tickets=no; ls "$d"/issues/*.md >/dev/null 2>&1 && has_tickets=yes
  if [ -f "$d/map.md" ] && [ ! -f "$d/spec.md" ]; then
    anyopen=no
    for f in "$d"/issues/*.md; do [ -f "$f" ] && is_open "$f" && anyopen=yes; done
    [ "$anyopen" = no ] && mapsclear="$mapsclear${mapsclear:+ }$feat"
    fr="$(frontier_of "$d/issues")"
    [ -n "$fr" ] && mapsfrontier="$mapsfrontier${mapsfrontier:+ }$feat: $fr"
    continue
  fi
  if [ -f "$d/spec.md" ] && [ "$has_tickets" = no ]; then nospectickets="$nospectickets${nospectickets:+ }$feat"; fi
  if [ "$has_tickets" = yes ]; then
    fr="$(frontier_of "$d/issues")"
    [ -n "$fr" ] && frontier="$frontier${frontier:+ }$fr"
  fi
done
echo "specs_without_tickets=$(list_or_none "$nospectickets")"
echo "frontier=$(list_or_none "$frontier")"
echo "maps_clear=$(list_or_none "$mapsclear")"
echo "maps_frontier=$(list_or_none "$mapsfrontier")"

# --- needs-triage issues ---
triage=""
for f in $(find .scratch -name '*.md' 2>/dev/null | sort); do
  [ "$(status_of "$f")" = needs-triage ] && triage="$triage${triage:+ }$f"
done
echo "needs_triage=$(list_or_none "$triage")"

# --- implemented requirements that still say TBD ---
tbd=""
for f in docs/requirements/*.md; do
  [ -f "$f" ] || continue
  [ "$(basename "$f")" = README.md ] && continue
  if tr -d '\r' < "$f" | awk '
    /^### / { st=""; if (hit) found=1; hit=0 }
    /^- Status: implemented/ { st="implemented" }
    /^- Verification:.*TBD/ { if (st == "implemented") hit=1 }
    END { if (hit) found=1; exit !found }'; then tbd="$tbd${tbd:+ }$f"; fi
done
echo "tbd_implemented=$(list_or_none "$tbd")"
