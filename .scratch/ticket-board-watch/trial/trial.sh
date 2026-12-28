#!/usr/bin/env bash
# Throwaway trial for ticket 04 of ticket-board-watch. Not part of the plugin.
#
#   trial.sh            write the page, open it, listen until stopped (foreground)
#   trial.sh status     say which listeners are alive, and what each recorded
#   trial.sh stop       stop every listener still alive
#
# TRIAL_NO_OPEN=1 writes the page without opening it.
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)" || exit 1
out="$here/out"

case "${1:-run}" in
  status)
    exec perl "$here/listener.pl" status "$out" ;;
  stop)
    for d in "$out"/run-*/; do [ -d "$d" ] && : > "$d/stop"; done
    sleep 2
    exec perl "$here/listener.pl" status "$out" ;;
  run) ;;
  *) echo "Usage: trial.sh [status|stop]" >&2; exit 2 ;;
esac

if [ -n "$CLAUDECODE" ]; then label=claude; else label=terminal; fi
run="$out/run-$(date +%Y%m%d-%H%M%S)-$label"
mkdir -p "$run" || exit 1
printf '*\n' > "$out/.gitignore"
cp "$here/page.html" "$run/index.html" || exit 1
page="$(cd "$run" && { pwd -W 2>/dev/null || pwd; })/index.html"

if [ -z "$TRIAL_NO_OPEN" ]; then
  case "$OSTYPE" in
    msys*|cygwin*) opener=(rundll32.exe url.dll,FileProtocolHandler); target="${page//\//\\}" ;;
    darwin*) opener=(open); target="$page" ;;
    *) opener=(xdg-open); target="$page" ;;
  esac
  # Once the listener has written the port and token.
  ( for _ in 1 2 3 4 5 6 7 8 9 10; do [ -f "$run/watch.js" ] && break; sleep 0.5; done
    "${opener[@]}" "$target" ) </dev/null >/dev/null 2>&1 &
fi

echo "Page: $page"
# A child of this script, not exec'd, as the watcher will be a child of board.sh.
# Nothing here reacts to the terminal or session ending: what happens then is the question.
perl "$here/listener.pl" run "$run"
