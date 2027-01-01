#!/usr/bin/env bash
# Builds the scratch repo for /conform trials: a few modules, a test, a vendored
# directory, tracked build output, a stale doc and a few legacy IDs, with Matt's
# setup already run. Pass --no-setup to leave out his CLAUDE.md section and
# docs/agents/, for the prerequisite case. Pass --installed to start from a
# partly conformed repo (format v1, aut reviewed, bil and cfg pending), for
# trials of re-runs. Pass --reviewed for a repo with every Area reviewed at the
# plugin's current format and two open items (a third with --legacy, naming the
# legacy doc), for the retire step (step 9). There req-aut-002 carries AUTH-13
# but states only part of that section, so the coverage pass must not count it.
# Pass --from <version> for the same repo as that format version left it, plus a
# retired Area, for trials of upgrades. It is built from that version's frozen
# copies in tests/fixtures/ (README, CLAUDE.md section and review text), with a
# Paths column only if its README has one; a version lacking a copy builds
# nothing. Add --no-progress to leave out progress.md. Not with --legacy.
# The source repos' tests/test_auth.py has one test that asserts its behaviour
# (audit) and three that don't, for the drafting step.
# Pass --empty for a repo with no source (docs and Matt's setup only), for the
# no-source path.
# Pass --monorepo for an unconformed monorepo: npm workspaces (packages/api and
# packages/web), a Component nested in api (plugins/sso, found by its manifest), a
# subfolder manifest outside the workspace (tools/cli), a folder found by its
# .scratch/ alone (services/worker), and a dependency under an ignored
# node_modules/ that is not a Component. api has a docs/ of its own and a docs/
# folder inside its source. There --adrs also gives packages/api a docs/adr/ of
# its own (a numbered ADR and a numberless one), and --legacy puts the legacy
# doc in packages/api/docs/specs/, for drafting and retiring in a Component.
# Add --adrs (after the first option, or alone) to include docs/adr/ for the ADR pass.
# Add --legacy (likewise; not with --empty) to include a legacy requirements doc,
# docs/specs/authentication.md, linked from docs/notes.md (and from an ADR with
# --adrs; without it there is no docs/adr/). With
# --installed it also commits aut's area file with a bare Source: to that doc,
# for the upgrade's pin rule.
# Add --standards (likewise) for a repo with its own CODING_STANDARDS.md, holding
# no ## Requirements section, for the append offer on install and (with
# --installed) on upgrade.
#   bash tests/conform-trial-setup.sh <new-directory> [--no-setup | --installed | --reviewed | --from <version> | --empty | --monorepo] [--adrs] [--legacy] [--standards] [--no-progress]

set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dir="${1:?usage: conform-trial-setup.sh <new-directory> [--no-setup | --installed | --reviewed | --from <version> | --empty | --monorepo] [--adrs] [--legacy] [--standards] [--no-progress]}"
# A repo is built in one mode, read from the second argument; a mode given anywhere
# else would be ignored, so it stops the setup.
place=0
for arg in "$@"; do
  place=$((place + 1))
  case "$arg" in
    --no-setup | --installed | --reviewed | --from | --empty | --monorepo | --root-only)
      [ "$place" -eq 2 ] || { echo "$arg: give one mode, right after the directory" >&2; exit 1; } ;;
  esac
done
case " $* " in *" --from "*)
  case " $* " in *" --legacy "*) echo "--from does not combine with --legacy" >&2; exit 1 ;; esac
  from="${3:?--from needs a format version, such as 13}"
  for f in requirements-readme claude-md-section coding-standards-requirements; do
    [ -f "$ROOT/tests/fixtures/$f.v$from.md" ] || { echo "no frozen copy of format v$from: tests/fixtures/$f.v$from.md is missing" >&2; exit 1; }
  done ;;
esac
case " $* " in *" --legacy "*) case " $* " in *" --empty "*) echo "--legacy needs source; it does not combine with --empty" >&2; exit 1 ;; esac ;; esac
[ ! -e "$dir" ] || { echo "$dir already exists" >&2; exit 1; }
mkdir -p "$dir"
cd "$dir"
git init -q -b main
git config core.autocrlf false   # no CRLF warnings on a Windows checkout
git config core.safecrlf false

if [ "${2:-}" = "--monorepo" ] || [ "${2:-}" = "--root-only" ]; then
mkdir -p docs scripts .scratch/release/issues node_modules/dep packages/api/src/auth packages/api/src/docs \
  packages/api/tests packages/api/docs packages/api/generated packages/api/plugins/sso packages/web/src \
  packages/web/dist tools/cli services/worker/.scratch/retry/issues
printf 'node_modules/\n' > .gitignore
printf '{ "private": true, "workspaces": ["packages/*"] }\n' > package.json
printf '#!/bin/sh\necho release\n' > scripts/release.sh
printf '{ "name": "dep" }\n' > node_modules/dep/package.json
printf '# Notes\n\nThe API locks an account after 3 failed sign-ins.\n' > docs/notes.md
printf '# Script the release\n\nStatus: ready-for-agent\n' > .scratch/release/issues/01-script-the-release.md
printf '{ "name": "api" }\n' > packages/api/package.json
printf '# AUTH-12: lock after 3 failures\ndef login(failures):\n    return failures < 3\n' > packages/api/src/auth/login.py
printf 'HELP = "usage: api"\n' > packages/api/src/docs/help.py
printf 'def test_locks_after_3_failures():\n    from src.auth.login import login\n\n    assert not login(3)\n' > packages/api/tests/test_login.py
printf '{ "openapi": "3.0.0" }\n' > packages/api/docs/schema.json
printf 'CLIENT = 1  # generated\n' > packages/api/generated/client.py
printf '{ "name": "sso" }\n' > packages/api/plugins/sso/package.json
printf 'export const redirect = (user) => "/sso/" + user;\n' > packages/api/plugins/sso/sso.js
printf '{ "name": "web" }\n' > packages/web/package.json
printf 'export const total = (items) => items.reduce((a, b) => a + b, 0);\n' > packages/web/src/cart.js
printf 'built\n' > packages/web/dist/app.js
printf '[project]\nname = "cli"\nversion = "0.1.0"\n' > tools/cli/pyproject.toml
printf 'print("cli")\n' > tools/cli/cli.py
printf '#!/bin/sh\necho working\n' > services/worker/run.sh
printf '# Retry a failed job\n\nStatus: ready-for-agent\n' > services/worker/.scratch/retry/issues/01-retry-a-failed-job.md
elif [ "${2:-}" != "--empty" ]; then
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


def test_wrong_password_records_a_failure():
    # hollow: it calls login, but asserts nothing about the recorded failure
    from src.auth.login import login

    class Store:
        failures = lambda self, user: 0
        check = lambda self, user, pw: False
        record_failure = lambda self, user: None

    store = Store()
    login("ann", "wrong", store)
    assert store is not None


def test_audit_entry_names_the_user():
    from src.auth.login import audit

    assert audit("ann") == "audit:ann"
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
  printf '\nSee [the retry policy](adr/retry-policy.md).\n' >> docs/notes.md
  # packages/api numbers its ADRs on its own: its numberless one gets 0002.
  if [ "${2:-}" = "--monorepo" ]; then
    mkdir -p packages/api/docs/adr
    printf '# Sessions\n\nSessions are server-side.\n' > packages/api/docs/adr/0001-sessions.md
    printf '# Lockout\n\nAccounts lock to slow password guessing.\n' > packages/api/docs/adr/lockout.md
  fi ;;
esac

# --legacy adds a legacy requirements doc with AUTH Legacy IDs. AUTH-12 and AUTH-13
# have code (login, audit); AUTH-14 (password reset) is the section no code covers.
# With --adrs an ADR (0001-use-postgres.md) links to it; docs/notes.md always does.
# Without --adrs there is no docs/adr/, so the retire step's coverage pass must
# create it for an ADR answer.
case " $* " in *" --legacy "*)
  # In a monorepo the doc is packages/api's.
  base=""; from_root=""
  if [ "${2:-}" = "--monorepo" ]; then base=packages/api/; from_root=../packages/api/docs/; fi
  mkdir -p "${base}docs/specs"
  cat > "${base}docs/specs/authentication.md" <<'MD'
# Authentication requirements

## AUTH-12: Lockout

After 5 failed sign-ins the account is locked.

## AUTH-13: Audit trail

Every sign-in attempt is recorded as `audit:<user>`.

## AUTH-14: Password reset

A locked-out user can reset their password from a link sent by email.
MD
  if [ -f docs/adr/0001-use-postgres.md ]; then
    printf '\nThe account rules (AUTH-12) are in [the authentication spec](%sspecs/authentication.md).\n' "${from_root:+../}${from_root:-../}" >> docs/adr/0001-use-postgres.md
  fi
  printf '\nSign-in rules: [authentication spec](%sspecs/authentication.md).\n' "$from_root" >> docs/notes.md ;;
esac

# --standards: the user's own coding standards, with no requirements review rules.
case " $* " in *" --standards "*)
  printf '# Coding standards\n\n## Style\n\n- Functions take what they use as arguments; no global state.\n' > CODING_STANDARDS.md ;;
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
  [ -f CODING_STANDARDS.md ] || { printf '# Coding standards\n\n'; tr -d '\r' < "$T/coding-standards-requirements.md"; } > CODING_STANDARDS.md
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

# --root-only: the monorepo, conformed at the plugin's current format with every
# Area at the root, for the re-run that moves them into Components. Of the Areas,
# aut, sso and crt each sit in one folder; msg spans web and api; job spans
# services/worker and the root's scripts/; cli's only test is the root's tests/; viw
# is pending and has no area file. Every path in the area files is from the root.
if [ "${2:-}" = "--root-only" ]; then
  T="$ROOT/templates"
  init="$(git rev-parse HEAD)"
  mkdir -p docs/requirements docs/stories tests packages/web/tests .scratch/conform
  printf '# AUTH-12: lock after 3 failures\n# req-aut-001\ndef login(failures):\n    return failures < 3\n' > packages/api/src/auth/login.py
  printf 'def test_req_aut_001_locks_after_3_failures():\n    from src.auth.login import login\n\n    assert not login(3)\n' > packages/api/tests/test_login.py
  printf 'test("req-crt-001 totals the items", () => {});\n' > packages/web/tests/cart.test.js
  printf 'def test_req_cli_001_prints_its_name():\n    pass\n' > tests/test_cli.py
  printf 'export const banner = (name) => "Hello " + name;\n' > packages/web/src/banner.js
  printf 'export const view = (x) => x;\n' > packages/web/src/view.js
  printf '# Lockout\n\n- As a user, I want my account locked after 3 failures.\n' > docs/stories/lockout.md

  { printf '\n'; tr -d '\r' < "$T/claude-md-section.md"; } >> CLAUDE.md
  rows=""
  while IFS='|' read -r code name file scope paths; do
    rows="$rows| $code | $name | $file | $scope | $paths |"'\n'
  done <<'ROWS'
aut|Authentication|authentication.md|Sign-in|/packages/api/src/auth/
sso|Single sign-on|single-sign-on.md|SSO redirect|/packages/api/plugins/sso/sso.js
crt|Cart|cart.md|Cart totals|/packages/web/src/cart.js
msg|Messages|messages.md|Greetings and help text|/packages/web/src/banner.js, /packages/api/src/docs/
job|Jobs|jobs.md|Worker and release scripts|/services/worker/run.sh, /scripts/
cli|Command line|command-line.md|The command line tool|/tools/cli/cli.py
viw|Views|views.md|Rendering|/packages/web/src/view.js
ROWS
  tr -d '\r' < "$T/requirements-readme.md" | awk -v rows="${rows%'\n'}" '{ if ($0 == "{{AREA_ROWS}}") { gsub(/\\n/, "\n", rows); print rows } else print }' > docs/requirements/README.md
  { printf '# Coding standards\n\n'; tr -d '\r' < "$T/coding-standards-requirements.md"; } > CODING_STANDARDS.md
  printf '# Manifests\n/package.json\n/packages/api/package.json\n/packages/api/plugins/sso/package.json\n/packages/web/package.json\n/tools/cli/pyproject.toml\n# Generated client\n/packages/api/generated/\n# Published schema\n/packages/api/docs/schema.json\n# Build output\n/packages/web/dist/\n# Snapshots\n*.snap\n# conform: pending areas\n# viw: Views\n/packages/web/src/view.js\n' > docs/requirements/.drift-ignore

  # area <file> <title> <code> <statement> <verification> <source>
  area() {
    printf '# %s (%s)\n\n%s.\n\n## Requirements\n\n### req-%s-001: %s\n\n%s\n\n- Status: implemented\n- Rationale: unknown (derived from code)\n- Verification: %s\n- Source: %s\n' "$2" "$3" "$2" "$3" "$2" "$4" "$5" "$6" > "docs/requirements/$1"
  }
  area authentication.md Authentication aut 'When a user fails sign-in 3 times, the system shall refuse the login.' 'test: packages/api/tests/test_login.py "test_req_aut_001_locks_after_3_failures"' 'docs/stories/lockout.md'
  printf '\n### req-aut-002: Keep the limit in the code\n\nThe system shall hold the failure limit in the login function.\n\n- Status: implemented\n- Rationale: unknown (derived from code)\n- Verification: inspection: packages/api/src/auth/login.py compares with 3\n- Source: docs/notes.md @ %s; conform (derived from code)\n' "$init" >> docs/requirements/authentication.md
  area single-sign-on.md 'Single sign-on' sso 'When a user is redirected, the system shall use the /sso/ path.' 'inspection: packages/api/plugins/sso/sso.js builds /sso/<user>' 'conform (derived from code)'
  area cart.md Cart crt 'When the cart is totalled, the system shall add up its items.' 'test: packages/web/tests/cart.test.js "req-crt-001 totals the items"' 'conform (derived from code)'
  area messages.md Messages msg 'When a banner is shown, the system shall greet the user by name.' 'inspection: packages/web/src/banner.js returns "Hello <name>"' 'conform (derived from code)'
  area jobs.md Jobs job 'When the worker runs, the system shall print "working".' 'inspection: services/worker/run.sh echoes working' 'conform (derived from code)'
  area command-line.md 'Command line' cli 'When the tool runs, the system shall print "cli".' 'test: tests/test_cli.py "test_req_cli_001_prints_its_name"' 'conform (derived from code)'

  {
    printf '# Conform progress\n\nFormat version: %s\n\n## Areas\n\n' "$(grep -o -m1 'stoops-skills:format v[0-9]*' docs/requirements/README.md | grep -o 'v[0-9]*$')"
    n=0
    for row in 'aut:Authentication:reviewed:/packages/api/src/auth/' 'sso:Single sign-on:reviewed:/packages/api/plugins/sso/sso.js' 'crt:Cart:reviewed:/packages/web/src/cart.js' 'msg:Messages:reviewed:/packages/web/src/banner.js, /packages/api/src/docs/' 'job:Jobs:reviewed:/services/worker/run.sh, /scripts/' 'cli:Command line:reviewed:/tools/cli/cli.py' 'viw:Views:pending:/packages/web/src/view.js'; do
      IFS=: read -r code name state paths <<< "$row"
      n=$((n + 1))
      printf '%s. %s — %s — %s\n   - paths: %s\n' "$n" "$code" "$name" "$state" "$paths"
    done
    printf '\n## Legacy ID patterns\n\n- `AUTH-\\d+` (e.g. AUTH-12 in packages/api/src/auth/login.py)\n\n## Open items\n\n- none yet\n'
  } > .scratch/conform/progress.md
  git add -A
  git -c user.name=trial -c user.email=trial@example.com commit -q -m "Install stoops-skills Requirements conventions"
fi

# --reviewed: every Area reviewed, at the plugin's current format, as the last
# Area's commit leaves a repo. With --legacy, progress.md lists the fixture doc
# as pending and aut's area file pins a Source: to it, for the retire step.
if [ "${2:-}" = "--reviewed" ] || [ "${2:-}" = "--from" ]; then
  if [ "$2" = "--from" ]; then
    F="$ROOT/tests/fixtures"
    readme_t="$F/requirements-readme.v$from.md"; section_t="$F/claude-md-section.v$from.md"; review_t="$F/coding-standards-requirements.v$from.md"
    retired=1
  else
    T="$ROOT/templates"
    readme_t="$T/requirements-readme.md"; section_t="$T/claude-md-section.md"; review_t="$T/coding-standards-requirements.md"
  fi
  # One row per Area, with a paths cell when that README's table has the column.
  paths=""; if tr -d '\r' < "$readme_t" | grep -q '^| Code .*| Paths |$'; then paths=1; fi
  row() { printf '| %s | %s | %s | %s |' "$1" "$2" "$3" "$4"; [ -z "$paths" ] || printf ' %s' "${5:+$5 }|"; }
  rows="$(row aut Authentication authentication.md Sign-in /src/auth/)\n$(row bil Billing billing.md Charges /src/billing/)\n$(row cfg Configuration configuration.md Settings /src/config/)"
  [ -z "${retired:-}" ] || rows="$rows\n$(row exp 'Export (retired)' export.md 'Nightly export' '')"
  ver="$(grep -o -m1 'stoops-skills:format v[0-9]*' "$readme_t" | grep -o 'v[0-9]*$')"
  init="$(git rev-parse HEAD)"
  mkdir -p docs/requirements .scratch/conform/issues
  { printf '\n'; tr -d '\r' < "$section_t"; } >> CLAUDE.md
  tr -d '\r' < "$readme_t" | awk -v rows="$rows" '{ if ($0 == "{{AREA_ROWS}}") { gsub(/\\n/, "\n", rows); print rows } else print }' > docs/requirements/README.md
  [ -f CODING_STANDARDS.md ] || { printf '# Coding standards\n\n'; tr -d '\r' < "$review_t"; } > CODING_STANDARDS.md
  printf '# Vendored code\n/vendor/\n# Build output\n/dist/\n' > docs/requirements/.drift-ignore
  src='conform (derived from code)'
  case " $* " in *" --legacy "*) src="docs/specs/authentication.md @ $init" ;; esac
  cat > docs/requirements/authentication.md <<MD
# Authentication (aut)

Sign-in, lockout and the audit trail.

## Requirements

### req-aut-001: Lock after repeated failures

When a user fails sign-in 3 times, the system shall lock the account.

- Status: approved
- Rationale: Slows password guessing.
- Verification: test: TBD
- Source: $src
- Legacy ID: AUTH-12

### req-aut-002: Format the audit entry

When asked for a user's audit entry, the system shall return \`audit:<user>\`.

- Status: proposed
- Rationale: unknown (derived from code)
- Verification: test: TBD
- Source: conform (derived from code)
- Legacy ID: AUTH-13
MD
  printf '# Billing (bil)\n\nCharges.\n\n## Requirements\n\n### req-bil-001: Charge the amount given\n\nWhen a charge is made, the system shall charge the amount given.\n\n- Status: proposed\n- Rationale: unknown (derived from code)\n- Verification: test: TBD\n- Source: conform (derived from code)\n- Legacy ID: BILL-3\n' > docs/requirements/billing.md
  printf '# Configuration (cfg)\n\nSettings.\n\n## Requirements\n\n### req-cfg-001: Debug off by default\n\nThe system shall start with debug output off.\n\n- Status: proposed\n- Rationale: unknown (derived from code)\n- Verification: test: TBD\n- Source: conform (derived from code)\n' > docs/requirements/configuration.md
  printf '# aut verification gaps\n\nStatus: needs-triage\n\n- req-aut-001: Lock after repeated failures (a test that 3 failures lock)\n- req-aut-002: Format the audit entry\n' > .scratch/conform/issues/01-aut-verification-gaps.md
  {
    printf '# Conform progress\n\nFormat version: %s\n\n## Areas\n\n' "$ver"
    printf '1. aut — Authentication — reviewed\n   - paths: /src/auth/\n2. bil — Billing — reviewed\n   - paths: /src/billing/\n3. cfg — Configuration — reviewed\n   - paths: /src/config/\n\n'
    printf '## Legacy ID patterns\n\n- `AUTH-\\d+` (e.g. AUTH-12 in src/auth/login.py)\n- `BILL-\\d+` (e.g. BILL-3 in src/billing/charge.py)\n\n'
    case " $* " in *" --legacy "*) printf '## Legacy requirements docs\n\nState: pending\n\n- docs/specs/authentication.md\n\n' ;; esac
    if [ -d docs/adr ]; then
      case " $* " in *" --adrs "*) printf '## ADRs\n\nState: pending\n\n' ;; *) printf '## ADRs\n\nState: reviewed\n\n' ;; esac
    fi
    printf '## Open items\n\n- Stale docs: docs/notes.md says the system emails receipts (removed in v2)\n- aut verification gaps: .scratch/conform/issues/01-aut-verification-gaps.md\n'
    # A stale-docs item naming the listed doc: the follow-ups ticket must pin it.
    case " $* " in *" --legacy "*) printf -- '- Stale docs: docs/specs/authentication.md (lockout at 5; the code locks at 3)\n' ;; esac
  } > .scratch/conform/progress.md
  case " $* " in *" --no-progress "*) rm .scratch/conform/progress.md ;; esac
  git add -A
  git -c user.name=trial -c user.email=trial@example.com commit -q -m "Conform all Areas (trial fixture)"
fi
echo "built $dir"
