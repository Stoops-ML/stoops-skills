#!/usr/bin/env bash
# The browser check for the Ticket board page: builds scratch repos, writes the
# page with skills/ticket-board/board.sh and drives it in a headless Chrome.
# Run it by hand whenever the page changes; neither tests/all.sh nor the commit
# hook does. CI runs every group but `speed`. It needs uv and Google Chrome.
#   bash tests/page-check.sh [group ...]    # no group: every group
#   bash tests/page-check.sh --except <group>    # every group but that one
# The groups, and the two overrides for trying the check itself, are in
# tests/page-check.py.

set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! command -v uv > /dev/null 2>&1; then
  echo "page-check: uv is missing (not on PATH), so nothing was checked" >&2
  exit 2
fi
# The bash running this, so Python doesn't pick up another one (WSL's, on Windows).
PAGE_CHECK_BASH="$(cygpath -w "$BASH" 2>/dev/null || echo "$BASH")" \
  exec uv run --no-project --script "$here/page-check.py" "$@"
