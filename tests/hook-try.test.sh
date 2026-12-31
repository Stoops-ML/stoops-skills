#!/usr/bin/env bash
# Covers: tests/hook-try.sh hooks/drift-check.sh lib/req-check.sh lib/trace-check.sh lib/paths.sh lib/test-patterns.gitignore lib/parse-command.pl lib/trailer-check.pl lib/area-table.pl lib/deny-json.pl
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

# The retire step's delete commit (conform step 9): deleting a doc the drift check
# doesn't exempt needs the trailer; deleting only exempt docs doesn't.
git reset -q
mkdir -p docs/specs; printf '%%PDF\n' > spec.pdf; printf '# Spec\n' > docs/specs/auth.md
git add -A; git -c user.name=t -c user.email=t@e commit -q -m "add docs"
git rm -q spec.pdf docs/specs/auth.md
[ "$(git diff --cached --name-only --diff-filter=D | wc -l)" -eq 2 ] && echo "ok   - two docs staged for deletion" || { echo "FAIL - docs not staged for deletion"; failed=1; }
check "deleting a root .pdf is denied without the trailer" 'git commit -m "Retire legacy requirements docs"' '^deny: '
check "deleting a root .pdf is allowed with the trailer" 'git commit -m "Retire legacy requirements docs" -m "Requirements: unchanged — legacy requirements docs retired"' '^allow$'
git reset -q -- spec.pdf; git checkout -q -- spec.pdf
[ -f spec.pdf ] && [ "$(git diff --cached --name-only --diff-filter=D)" = "docs/specs/auth.md" ] && echo "ok   - only the exempt doc staged for deletion" || { echo "FAIL - staging for the all-exempt case"; failed=1; }
check "deleting only exempt docs is allowed without the trailer" 'git commit -m "Retire legacy requirements docs"' '^allow$'

exit "$failed"
