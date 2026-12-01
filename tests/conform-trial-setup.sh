#!/usr/bin/env bash
# Builds the scratch repo for /conform trials: a few modules, a test, a vendored
# directory, tracked build output, a stale doc and a few legacy IDs, with Matt's
# setup already run. Pass --no-setup to leave out his CLAUDE.md section and
# docs/agents/, for the prerequisite case.
#   bash tests/conform-trial-setup.sh <new-directory> [--no-setup]

set -eu
dir="${1:?usage: conform-trial-setup.sh <new-directory> [--no-setup]}"
[ ! -e "$dir" ] || { echo "$dir already exists" >&2; exit 1; }
mkdir -p "$dir"/{src/auth,src/billing,src/config,tests,vendor/lib,dist}
cd "$dir"
git init -q -b main

printf '# AUTH-12: lock account after 5 failures\ndef login(user, pw): return True\n' > src/auth/login.py
printf 'def charge(x): return x  # BILL-3\n' > src/billing/charge.py
printf 'DEBUG = False\n' > src/config/settings.py
printf 'def test_lock(): pass  # AUTH-12\n' > tests/test_auth.py
printf 'x = 1\n' > vendor/lib/v.py
printf 'built\n' > dist/app.js
printf '# Notes\n\nThe system emails receipts (removed in v2). See REQ-77.\n' > docs-notes.md
mkdir -p docs && mv docs-notes.md docs/notes.md
printf '# Trial\n\n## Language\n\n**Account**:\nA user login.\n' > GLOSSARY.md

if [ "${2:-}" != "--no-setup" ]; then
  mkdir -p docs/agents
  printf '# Issue tracker: Local Markdown\n' > docs/agents/issue-tracker.md
  printf '## Agent skills\n\n### Issue tracker\n\nSee docs/agents/issue-tracker.md\n' > CLAUDE.md
fi

git add -A
git -c user.name=trial -c user.email=trial@example.com commit -q -m "Initial trial repo"
echo "built $dir"
