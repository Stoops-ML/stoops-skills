#!/usr/bin/env bash
# Tests tests/hook-try.sh: a staged source file is denied alone and allowed with
# an em-dash `Requirements: unchanged — <reason>` trailer (non-ASCII must reach
# the drift check intact). Fast.
#   bash tests/hook-try.test.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
failed=0

cd "$tmp" || exit 1
git init -q -b main; git config core.autocrlf false
mkdir -p docs/requirements
printf '# Requirements\n' > docs/requirements/README.md
: > docs/requirements/.drift-ignore
git add -A; git -c user.name=t -c user.email=t@e commit -q -m init
mkdir src; printf 'x = 1\n' > src/app.py; git add src/app.py

check() {   # check <name> <command> <want-regex>
  got="$(bash "$ROOT/tests/hook-try.sh" "$tmp" "$2")"
  if printf '%s' "$got" | grep -Eq "$3"; then echo "ok   - $1"; else echo "FAIL - $1: got '$got'"; failed=1; fi
}

check "source alone is denied" 'git commit -m "add app"' '^deny: '
check "em-dash trailer is allowed" 'git commit -m "scaffold" -m "Requirements: unchanged — scaffold, no behaviour yet"' '^allow$'

exit "$failed"
