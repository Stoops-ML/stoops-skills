#!/usr/bin/env bash
# Covers: hooks/board-refresh.sh lib/board-rewrite.sh lib/board-changes.pl skills/ticket-board/board.sh lib/tickets.sh lib/trace-check.sh lib/paths.sh lib/req-check.sh lib/req-reader.pl lib/test-patterns.gitignore
# Process-count guard for the ticket board (skills/ticket-board/board.sh) and the hook
# that rewrites its page (hooks/board-refresh.sh). A process start costs about 80 ms
# on Windows, so the board reads tickets with bash builtins (lib/tickets.sh) and starts a
# fixed number of processes however many tickets there are.
#   bash tests/ticket-perf.test.sh
# Builds a scratch repo of 25 and then 50 tickets across two features, with a
# further 5 and then 10 features that have only a Spec and as many Components, each
# ticket blocked by the next two so the frontier is the last ticket, and runs each
# script with PATH set to a shim directory whose commands log their name before
# exec'ing the real one. The count of logged starts must stay within the same
# fixed bound at both sizes. Subshells don't show up here; check for them in review.
# A command the scripts use that the shim lacks fails the run, which the
# same-output check catches: add it to CMDS. The platform's opener (--html) is
# shimmed apart: its shim logs and runs nothing, so no window opens.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOARD="$ROOT/skills/ticket-board/board.sh"
HOOK="$ROOT/hooks/board-refresh.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
failed=0 ran=0

# The most process starts each run may make. A start per ticket would exceed it at 25.
BOARD_BOUND=2 HTML_BOUND=5
HOOK_NO_PAGE_BOUND=0 HOOK_UNCHANGED_BOUND=1 HOOK_REWRITE_BOUND=5
CMDS=(awk basename bash cat cut date dirname find git grep head ls mkdir mktemp perl rm sed sort tr wc)

BASH_BIN="$(type -P bash)" || { echo "FAIL - bash not found"; exit 1; }
shim="$tmp/shim"; mkdir "$shim" || exit 1
for c in "${CMDS[@]}"; do
  real="$(type -P "$c")" || { echo "FAIL - setup: $c not found on PATH"; exit 1; }
  printf '#!%s\nprintf %%s\\\\n %q >> "$TICKET_PERF_LOG"\nexec %q "$@"\n' "$BASH_BIN" "$c" "$real" > "$shim/$c"
done
openers="$tmp/openers"; mkdir "$openers"
for c in rundll32.exe open xdg-open; do
  printf '#!%s\nprintf %%s\\\\n %q >> "${TICKET_PERF_LOG:-/dev/null}"\n' "$BASH_BIN" "$c" > "$shim/$c"
  cp "$shim/$c" "$openers/$c"
done
chmod +x "$shim"/* "$openers"/* || exit 1

build() {   # build <n>: a repo in $tmp/repo-<n> with n tickets, half under a spec and half under a map
  r="$tmp/repo-$1"; mkdir -p "$r" && cd "$r" || exit 1
  git init -q -b main; git config core.autocrlf false
  local feat half=$(($1 / 2)) i
  for feat in chain map; do
    mkdir -p ".scratch/$feat/issues"
    [ "$feat" = chain ] && printf '# Chain\n' > ".scratch/$feat/spec.md" || printf '# Map\n' > ".scratch/$feat/map.md"
    for ((i = 1; i <= half; i++)); do
      local status=ready-for-agent blocked=none
      [ $((i % 5)) = 0 ] && status=resolved
      [ "$i" -lt "$half" ] && blocked="$(printf '%02d' $((i + 1)))"
      [ $((i + 1)) -lt "$half" ] && blocked="$blocked, $(printf '%02d' $((i + 2))) (and its tests)"
      # The first of each waits on another Feature's by its path too, which costs no start either.
      [ "$feat.$i" != chain.1 ] || blocked="$blocked, .scratch/map/issues/01-t.md"
      printf '# %02d: Ticket %d\n\n**Blocked by:** %s\n\n**Status:** %s\n\n**Type:** task\n' \
        "$i" "$i" "$blocked" "$status" > "$(printf '.scratch/%s/issues/%02d-t.md' "$feat" "$i")"
    done
  done
  # More features as n grows, so that a start per feature fails too, and Components (subfolders
  # with their own .scratch/ or docs/requirements/), so that a start per Component does.
  for ((i = 1; i <= $1 / 5; i++)); do
    mkdir -p ".scratch/planned-$i"; printf '# Spec\n' > ".scratch/planned-$i/spec.md"
    mkdir -p "part-$i/.scratch/f/issues" "part-$i/docs/requirements" "part-$i/nested-$i/.scratch/g"
    printf '# 01: Part %d\n\n**Status:** resolved\n' "$i" > "part-$i/.scratch/f/issues/01-t.md"
    printf '# Requirements\n' > "part-$i/docs/requirements/README.md"; printf '# Spec\n' > "part-$i/nested-$i/.scratch/g/spec.md"
  done
  git add -A; git -c user.name=t -c user.email=t@e commit -q -m init
}

# starts <name> <bound> <script> [args...]: run the script under the shim from the repo root;
# its stdout must match a run without the shim and name the frontier ticket, and the
# number of process starts must be at most the bound.
starts() {
  local name="$1" bound="$2" want got n log="$tmp/log"; shift 2
  ran=$((ran + 1))
  want="$(PATH="$openers:$PATH" "$BASH_BIN" "$@" 2>&1)"
  : > "$log"
  # The opener is left in the background: it inherits fd 3, the captured pipe, so the
  # substitution returns only once it has logged its start.
  got="$(PATH="$shim" TICKET_PERF_LOG="$log" "$BASH_BIN" "$@" 3>&1 2>&1)"
  local -a lines=(); mapfile -t lines < "$log"; n="${#lines[@]}"
  if [ "$got" != "$want" ]; then
    echo "FAIL - $name: output under the shim differs (a command missing from CMDS?):"; printf '%s\n' "$got"; failed=1
  elif [[ $want != *'[frontier]'* ]]; then
    echo "FAIL - $name: no frontier in the output:"; printf '%s\n' "$want"; failed=1
  elif [[ " $* " == *" --html "* && " ${lines[*]} " != @(*" rundll32.exe "*|*" open "*|*" xdg-open "*) ]]; then
    echo "FAIL - $name: the opener's start was not counted:"; printf '%s\n' "${lines[@]}"; failed=1
  elif [ "$n" -gt "$bound" ]; then
    echo "FAIL - $name: $n process starts, bound $bound:"; printf '%s\n' "${lines[@]}" | sort | uniq -c; failed=1
  else echo "ok   - $name ($n process starts, bound $bound)"; fi
}

# hook_starts <name> <bound> <rewritten|untouched>: the same for the board refresh hook, given
# an event in the repo, which must print nothing and leave the page rewritten or as it was.
page_version() { grep -o '"version":"[-0-9]*"' .scratch/.status/index.html 2>/dev/null; }
hook_starts() {
  local name="$1" bound="$2" want="$3" before said did=untouched n log="$tmp/log" dir
  ran=$((ran + 1))
  dir="$(pwd -W 2>/dev/null || pwd)"; before="$(page_version)"
  : > "$log"
  said="$(printf '{"session_id":"s","cwd":"%s","hook_event_name":"Stop"}' "$dir" | PATH="$shim" TICKET_PERF_LOG="$log" "$BASH_BIN" "$HOOK" 2>&1)"
  local -a lines=(); mapfile -t lines < "$log"; n="${#lines[@]}"
  [ "$before" = "$(page_version)" ] || did=rewritten
  if [ -n "$said" ]; then echo "FAIL - $name: the hook printed: $said"; failed=1
  elif [ -n "$before" ] && [[ " ${lines[*]} " != *" perl "* ]]; then
    echo "FAIL - $name: the hook never looked for changes"; failed=1
  elif [ "$did" != "$want" ]; then echo "FAIL - $name: the page was $did (a command missing from CMDS?)"; failed=1
  elif [ "$n" -gt "$bound" ]; then
    echo "FAIL - $name: $n process starts, bound $bound:"; printf '%s\n' "${lines[@]}" | sort | uniq -c; failed=1
  else echo "ok   - $name ($n process starts, bound $bound)"; fi
}

for n in 25 50; do
  build "$n"
  hook_starts "hook with no page, $n tickets" "$HOOK_NO_PAGE_BOUND" untouched
  # The board dates its list of folders from when it began reading, and a look takes a folder
  # changed up to 0.1 s before that for changed, and asks git. A fast machine builds the repo
  # and writes the page within that.
  sleep 0.2
  "$BASH_BIN" "$BOARD" --html --no-open >/dev/null
  [ -n "$(page_version)" ] || { echo "FAIL - setup: the board script wrote no page"; exit 1; }
  hook_starts "hook with nothing changed, $n tickets" "$HOOK_UNCHANGED_BOUND" untouched
  for f in .scratch/*/issues/*.md part-*/.scratch/*/issues/*.md; do echo >> "$f"; done
  hook_starts "hook with every ticket changed, $n tickets" "$HOOK_REWRITE_BOUND" rewritten
  starts "board --all, $n tickets" "$BOARD_BOUND" "$BOARD" --all
  starts "board --html, $n tickets" "$HTML_BOUND" "$BOARD" --html
done

[ "$failed" = 0 ] && echo "all passed ($ran cases)" || { echo "FAILED"; exit 1; }
