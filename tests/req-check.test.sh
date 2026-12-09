#!/usr/bin/env bash
# Tests lib/req-check.sh at its command line: area-file paths in; findings on
# stdout, errors on stderr, and the exit code out. Each case writes its own
# area files into a scratch directory.
#   bash tests/req-check.test.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/lib/req-check.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cd "$tmp" || exit 1
failed=0

# expect <name> <exit-code> <stdout> [args...]: stdout must match exactly.
expect() {
  local name="$1" want_code="$2" want_out="$3"; shift 3
  out="$(bash "$CHECK" "$@" 2>"$tmp/err")"; code=$?
  if [ "$code" = "$want_code" ] && [ "$out" = "$want_out" ]; then
    echo "ok   - $name"
  else
    echo "FAIL - $name: exit $code, want $want_code; stdout: [$out], want [$want_out]; stderr: $(cat "$tmp/err")"; failed=1
  fi
}

header() {   # the header and scope of an area file, with "shall" in both
  printf '# Authentication (aut)\n\nThe system shall authenticate users; this area says what it shall do.\n\n## Requirements\n\n'
}

{ header; cat <<'EOF'
### req-aut-001: Parser has no side effects

The parser shall not mutate its inputs and shall have no side effects other than logging.

- Status: approved
- Rationale: Callers reuse their inputs.
- Verification: test: TBD
- Source: docs/stories/parser.md
EOF
} > issue.md
expect "the issue's sentence is reported with count 2" 1 'issue.md: req-aut-001: 2 "shall"s' issue.md

{ header; cat <<'EOF'
### req-aut-002: Lock after repeated failures

When a user fails sign-in 5 times, the system SHALL lock the account
and Shall email the user.

- Status: proposed
- Rationale: unknown (derived from code)
- Verification: TBD
- Source: conform (derived from code)
EOF
} > wrapped.md
expect "a Statement wrapped over two lines with SHALL and Shall is reported" 1 'wrapped.md: req-aut-002: 2 "shall"s' wrapped.md

# One reported requirement among the ones that must not be, so the case fails
# if the script reads nothing.
{ header; cat <<'EOF'
### ~~req-aut-001~~: Old lockout (retired)

The system shall lock the account and shall notify support.

- Status: retired
- Rationale: The system shall not page support at night, and shall batch it.
- Verification: test: TBD
- Source: docs/stories/old.md
- Retired: replaced by req-aut-003 (docs/stories/lockout.md)

### req-aut-003: Lock after repeated failures

When a user fails sign-in 5 times, the system shall lock the account.

- Status: approved
- Rationale: The system shall slow guessing; support shall not be paged.
- Verification: test: TBD
- Source: docs/stories/lockout.md

### req-aut-004: Marshall the session

The system shall marshall each session into a shallow copy.

- Status: approved
- Rationale: Cheap copies.
- Verification: test: TBD
- Source: docs/stories/lockout.md

### req-aut-005: Two shalls

The system shall log out idle users and shall clear their tokens.

- Status: approved
- Rationale: Idle sessions leak.
- Verification: test: TBD
- Source: docs/stories/lockout.md
EOF
} > mixed.md
expect "single shall, retired, attribute and header shalls, marshall and shallow are not reported" \
  1 'mixed.md: req-aut-005: 2 "shall"s' mixed.md

expect "several files: each finding names its own file" 1 \
  "$(printf 'issue.md: req-aut-001: 2 "shall"s\nmixed.md: req-aut-005: 2 "shall"s\nwrapped.md: req-aut-002: 2 "shall"s')" \
  issue.md mixed.md wrapped.md

if [ ! -e missing.md ]; then echo "ok   - missing.md does not exist"; else echo "FAIL - missing.md exists"; failed=1; fi
expect "a missing file exits 2" 2 "" missing.md
if [ -s "$tmp/err" ]; then echo "ok   - a missing file prints to stderr"; else echo "FAIL - a missing file printed nothing to stderr"; failed=1; fi

mkdir adir
if [ -d adir ]; then echo "ok   - adir is a directory"; else echo "FAIL - adir is missing"; failed=1; fi
expect "a directory exits 2" 2 "" adir

header > empty.md
if grep -q '^## Requirements' empty.md; then echo "ok   - empty.md has a header"; else echo "FAIL - empty.md has no header"; failed=1; fi
expect "an empty area file (header, no requirements) exits 0" 0 "" empty.md

printf '### req-aut-006 No colon\n\nThe system shall work.\n' > badhead.md
expect "a ### req- heading it can't parse exits 2" 2 "" badhead.md

sed 's/$/\r/' wrapped.md > crlf.md
# Count CR bytes with tr: Git Bash's grep ignores CR.
if [ "$(tr -cd '\r' < crlf.md | wc -c)" -gt 0 ]; then echo "ok   - crlf.md has CRLF line endings"; else echo "FAIL - crlf.md has no CR"; failed=1; fi
expect "a CRLF area file gives the same result as its LF copy" 1 'crlf.md: req-aut-002: 2 "shall"s' crlf.md

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
