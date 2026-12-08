#!/usr/bin/env bash
# Builds the scratch repo for /conform trials: a few modules, a test, a vendored
# directory, tracked build output, a stale doc and a few legacy IDs, with Matt's
# setup already run. Pass --no-setup to leave out his CLAUDE.md section and
# docs/agents/, for the prerequisite case. Pass --installed to start from a
# partly conformed repo (format v1, aut reviewed, bil and cfg pending), for
# trials of re-runs. Pass --empty for a repo with no source (docs and Matt's
# setup only), for the no-source path.
# Add --adrs (after the first option, or alone) to include docs/adr/ for the ADR pass.
# Add --legacy (likewise; not with --empty) to include a legacy requirements doc,
# docs/specs/authentication.md, linked from an ADR and from docs/notes.md. With
# --installed it also commits aut's area file with a bare Source: to that doc,
# for the upgrade's pin rule.
#   bash tests/conform-trial-setup.sh <new-directory> [--no-setup | --installed | --empty] [--adrs] [--legacy]

set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dir="${1:?usage: conform-trial-setup.sh <new-directory> [--no-setup | --installed | --empty] [--adrs] [--legacy]}"
case " $* " in *" --legacy "*) case " $* " in *" --empty "*) echo "--legacy needs source; it does not combine with --empty" >&2; exit 1 ;; esac ;; esac
[ ! -e "$dir" ] || { echo "$dir already exists" >&2; exit 1; }
mkdir -p "$dir"
cd "$dir"
git init -q -b main
git config core.autocrlf false   # no CRLF warnings on a Windows checkout
git config core.safecrlf false

if [ "${2:-}" != "--empty" ]; then
mkdir -p src/auth src/billing src/config tests vendor/lib dist
DOC_LIMIT=5   # what the docs and tests claim; the code deliberately differs
cat > src/auth/login.py <<PY
# AUTH-12: lock account after repeated failures
MAX_FAILURES = 3  # the docs and tests say $DOC_LIMIT


def login(user, pw, store):
    if store.failures(user) >= MAX_FAILURES:
        raise PermissionError("account locked")
    if not store.check(user, pw):
        store.record_failure(user)
        return False
    return True


def audit(user):
    return "audit:" + user
PY
printf 'def charge(x): return x  # BILL-3\n' > src/billing/charge.py
printf 'DEBUG = False\n' > src/config/settings.py
cat > tests/test_auth.py <<PY
def test_locks_after_${DOC_LIMIT}_failures():  # AUTH-12
    # asserts the documented limit; the code locks at a lower one
    assert True


def test_login_succeeds_with_valid_password():
    assert True
PY
printf 'x = 1\n' > vendor/lib/v.py
printf 'built\n' > dist/app.js
printf '# Notes\n\nThe system emails receipts (removed in v2). See REQ-77.\nAccounts lock after 5 failed sign-ins (AUTH-12).\n' > docs-notes.md
mkdir -p docs && mv docs-notes.md docs/notes.md
else
mkdir -p docs
printf '# Notes\n\nNothing built yet.\n' > docs/notes.md
fi
printf '# Trial\n\n## Language\n\n**Account**:\nA user login.\n' > GLOSSARY.md

# --adrs (with any other option) adds docs/adr/: one numbered ADR, one numberless
# (retry-policy.md, linked from docs/notes.md), one with no title, and a pair
# sharing number 0003. The highest number is 0003, so the numberless one gets 0004.
case " $* " in *" --adrs "*)
  mkdir -p docs/adr
  printf '# Use Postgres\n\nWe store accounts in Postgres.\n' > docs/adr/0001-use-postgres.md
  printf 'We log JSON lines to stdout.\n\nConsequence: no log files to rotate.\n' > docs/adr/0002-logging.md
  printf '# Use a queue\n\nJobs go through a queue.\n' > docs/adr/0003-queue-choice.md
  printf '# Use a cache\n\nReads go through a cache.\n' > docs/adr/0003-cache-choice.md
  printf '# Retry policy\n\nFailed jobs retry three times.\n' > docs/adr/retry-policy.md
  printf '\nSee [the retry policy](adr/retry-policy.md).\n' >> docs/notes.md ;;
esac

# --legacy adds a legacy requirements doc with AUTH Legacy IDs. AUTH-12 and AUTH-13
# have code (login, audit); AUTH-14 (password reset) is the section no code covers.
# An ADR links to it (0001-use-postgres.md with --adrs, else a new 0001), and so
# does docs/notes.md.
case " $* " in *" --legacy "*)
  mkdir -p docs/specs docs/adr
  cat > docs/specs/authentication.md <<'MD'
# Authentication requirements

## AUTH-12: Lockout

After 5 failed sign-ins the account is locked.

## AUTH-13: Audit trail

Every sign-in attempt is recorded as `audit:<user>`.

## AUTH-14: Password reset

A locked-out user can reset their password from a link sent by email.
MD
  if [ -f docs/adr/0001-use-postgres.md ]; then
    printf '\nThe account rules are in [the authentication spec](../specs/authentication.md).\n' >> docs/adr/0001-use-postgres.md
  else
    printf '# Lock accounts instead of throttling\n\nRepeated failed sign-ins lock the account; see [the authentication spec](../specs/authentication.md).\n' > docs/adr/0001-lock-accounts.md
  fi
  printf '\nSign-in rules: [authentication spec](specs/authentication.md).\n' >> docs/notes.md ;;
esac

if [ "${2:-}" != "--no-setup" ]; then
  mkdir -p docs/agents
  printf '# Issue tracker: Local Markdown\n' > docs/agents/issue-tracker.md
  printf '## Agent skills\n\n### Issue tracker\n\nSee docs/agents/issue-tracker.md\n' > CLAUDE.md
fi

git add -A
git -c user.name=trial -c user.email=trial@example.com commit -q -m "Initial trial repo"

if [ "${2:-}" = "--installed" ]; then
  T="$ROOT/templates"
  F="$ROOT/tests/fixtures"
  mkdir -p docs/requirements .scratch/conform
  # The installed conventions text is the frozen v1 copy in tests/fixtures, so
  # re-runs have an old version to upgrade from whatever the templates become.
  { printf '\n'; tr -d '\r' < "$F/claude-md-section.v1.md"; } >> CLAUDE.md
  rows='| aut | Authentication | authentication.md | Sign-in |\n| bil | Billing | billing.md | Charges |\n| cfg | Configuration | configuration.md | Settings |'
  tr -d '\r' < "$F/requirements-readme.v1.md" | awk -v rows="$rows" '{ if ($0 == "{{AREA_ROWS}}") { gsub(/\\n/, "\n", rows); print rows } else print }' > docs/requirements/README.md
  { printf '# Coding standards\n\n'; tr -d '\r' < "$T/coding-standards-requirements.md"; } > CODING_STANDARDS.md
  printf '# conform: pending areas\n# bil: Billing\n/src/billing/\n# cfg: Configuration\n/src/config/\n' > docs/requirements/.drift-ignore
  printf '# Conform progress\n\nFormat version: v1\n\n## Areas\n\n1. aut — Authentication — reviewed\n   - paths: /src/auth/\n2. bil — Billing — pending\n   - paths: /src/billing/\n3. cfg — Configuration — pending\n   - paths: /src/config/\n\n## Open items\n\n- none yet\n' > .scratch/conform/progress.md
  git add -A
  git -c user.name=trial -c user.email=trial@example.com commit -q -m "Install stoops-skills Requirements conventions"
  # With --legacy, aut's area file is committed as an older format left it: bare
  # Source: entries to the legacy doc (req-aut-001, and req-aut-006 in a later
  # commit), one already pinned (req-aut-003, to the initial commit), and entries
  # the upgrade leaves alone: conform (derived from code), a Spec path and a
  # stories file (req-aut-002, req-aut-004, req-aut-005).
  case " $* " in *" --legacy "*)
    pin="$(git rev-parse HEAD~1)"
    cat > docs/requirements/authentication.md <<MD
# Authentication (aut)

Sign-in, lockout and the audit trail.

## Requirements

### req-aut-001: Lock after repeated failures

When a user fails sign-in 3 times, the system shall lock the account.

- Status: implemented
- Rationale: Slows password guessing.
- Verification: test: tests/test_auth.py "test_locks_after_5_failures"
- Source: docs/specs/authentication.md
- Legacy ID: AUTH-12

### req-aut-002: Record every sign-in attempt

When a user attempts to sign in, the system shall record \`audit:<user>\`.

- Status: implemented
- Rationale: unknown (derived from code)
- Verification: TBD
- Source: conform (derived from code)
- Legacy ID: AUTH-13

### req-aut-003: Reject a locked account

When a locked account signs in, the system shall refuse with "account locked".

- Status: implemented
- Rationale: A lock that sign-in ignores protects nothing.
- Verification: inspection: src/auth/login.py raises PermissionError
- Source: docs/specs/authentication.md @ $pin

### req-aut-004: Accept a valid password

When a user signs in with a valid password, the system shall let them in.

- Status: implemented
- Rationale: Sign-in is the point of the Area.
- Verification: test: tests/test_auth.py "test_login_succeeds_with_valid_password"
- Source: .scratch/login-hardening/spec.md

### req-aut-005: Show the lock message

When sign-in is refused for a locked account, the system shall say the account is locked.

- Status: implemented
- Rationale: Users need to know why sign-in failed.
- Verification: inspection: src/auth/login.py message "account locked"
- Source: docs/stories/login-hardening.md
MD
    git add -A
    git -c user.name=trial -c user.email=trial@example.com commit -q -m "Conform aut: Authentication requirements"
    # A later requirement with the same bare Source: text as req-aut-001: its pin
    # must be this commit, not the one that first added that text.
    cat >> docs/requirements/authentication.md <<'MD'

### req-aut-006: Write the audit entry before checking the password

When a user attempts to sign in, the system shall write the audit entry before checking the password.

- Status: proposed
- Rationale: unknown (derived from code)
- Verification: TBD
- Source: docs/specs/authentication.md
MD
    git add -A
    git -c user.name=trial -c user.email=trial@example.com commit -q -m "Add req-aut-006" ;;
  esac
fi
echo "built $dir"
