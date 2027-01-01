#!/usr/bin/env bash
# Covers: always lib/req-check.sh lib/req-reader.pl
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
# Leaves the run's stderr in $err for the caller to check.
expect() {
  local name="$1" want_code="$2" want_out="$3"; shift 3
  out="$(bash "$CHECK" "$@" 2>"$tmp/err")"; code=$?; err="$(cat "$tmp/err")"
  if [ "$code" = "$want_code" ] && [ "$out" = "$want_out" ]; then
    echo "ok   - $name"
  else
    echo "FAIL - $name: exit $code, want $want_code; stdout: [$out], want [$want_out]; stderr: $err"; failed=1
  fi
}
# check <name> <command...>: passes when the command succeeds.
check() {
  local name="$1"; shift
  if "$@"; then echo "ok   - $name"; else echo "FAIL - $name"; failed=1; fi
}
has_cr() { [ "$(tr -cd '\r' < "$1" | wc -c)" -gt 0 ]; }   # Git Bash's grep ignores CR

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

# A Statement ends at its first attribute line, `- Status:`; a list item or a
# line starting with `#` inside it doesn't end it.
{ header; cat <<'EOF'
### req-aut-007: Banner when locked

The system shall show a banner on these pages:
- When locked: the banner shall name the unlock time.
#2 of the banner's lines lists support.

- Status: approved
- Rationale: Users ask why they can't sign in.
- Verification: test: TBD
- Source: docs/stories/lockout.md
EOF
} > listed.md
expect "a list item or a # line inside a Statement is counted" 1 'listed.md: req-aut-007: 2 "shall"s' listed.md

check "missing.md does not exist" test ! -e missing.md
expect "a missing file exits 2" 2 "" missing.md
check "a missing file prints to stderr" test -n "$err"

mkdir adir
check "adir is a directory" test -d adir
expect "a directory exits 2" 2 "" adir

header > empty.md
check "empty.md has a header" grep -q '^## Requirements' empty.md
expect "an empty area file (header, no requirements) exits 0" 0 "" empty.md

# Each heading that looks like a requirement but isn't in the exact live or
# retired form is an error, never skipped.
n=0
while IFS= read -r head; do
  n=$((n + 1)); printf '%s\n\nThe system shall work.\n\n- Status: approved\n' "$head" > "badhead$n.md"
  expect "heading it can't parse exits 2: $head" 2 "" "badhead$n.md"
  check "  and names the file on stderr: $head" eval 'case "$err" in *badhead$n.md*) true ;; *) false ;; esac'
done <<'EOF'
### req-aut-006 No colon
### req-aut-006:No space
###  req-aut-006: Two spaces
###req-aut-006: No space after the hashes
### Req-aut-006: Capital R
#### req-aut-006: Four hashes
### req-au-006: Two-letter code
### req-aut-x6: Letters in the number
### ~~req-aut-006: Retired with no closing tildes
EOF

sed 's/$/\r/' wrapped.md > crlf.md
check "crlf.md has CRLF line endings" has_cr crlf.md
expect "a CRLF area file gives the same result as its LF copy" 1 'crlf.md: req-aut-002: 2 "shall"s' crlf.md

# --statements: each live requirement's Statement, as NUL-terminated
# `<file>`, `<id>`, `<statement>` (CR dropped, outer whitespace trimmed), shown
# here with each NUL as `|`.
statements() {
  local name="$1" want_code="$2" want_out="$3"; shift 3
  out="$(bash "$CHECK" --statements "$@" 2>"$tmp/err" | tr '\0' '|'; exit "${PIPESTATUS[0]}")"; code=$?; err="$(cat "$tmp/err")"
  if [ "$code" = "$want_code" ] && [ "$out" = "$want_out" ]; then
    echo "ok   - $name"
  else
    echo "FAIL - $name: exit $code, want $want_code; stdout: [$out], want [$want_out]; stderr: $err"; failed=1
  fi
}
statements "--statements prints each live Statement whole, with no finding needed" 0 \
  "$(printf 'listed.md|req-aut-007|The system shall show a banner on these pages:\n- When locked: the banner shall name the unlock time.\n#2 of the banner'\''s lines lists support.|issue.md|req-aut-001|The parser shall not mutate its inputs and shall have no side effects other than logging.|')" \
  listed.md issue.md
statements "--statements leaves out a retired requirement" 0 \
  "$(printf 'mixed.md|req-aut-003|When a user fails sign-in 5 times, the system shall lock the account.|mixed.md|req-aut-004|The system shall marshall each session into a shallow copy.|mixed.md|req-aut-005|The system shall log out idle users and shall clear their tokens.|')" \
  mixed.md
statements "--statements reads a CRLF file as its LF copy" 0 \
  "$(printf 'crlf.md|req-aut-002|When a user fails sign-in 5 times, the system SHALL lock the account\nand Shall email the user.|')" \
  crlf.md
statements "--statements on a heading it can't parse exits 2" 2 "" badhead1.md
statements "--statements with no file exits 2" 2 ""

# A NUL byte would cut a Statement short where --statements separates fields.
{ header; printf '### req-aut-008: Nul\n\nThe system shall work.\0 It shall also log.\n\n- Status: approved\n'; } > nul.md
check "nul.md holds a NUL byte" test "$(tr -cd '\0' < nul.md | wc -c)" -gt 0
expect "a NUL byte in an area file exits 2" 2 "" nul.md
check "  and names the file on stderr" eval 'case "$err" in *nul.md*NUL*) true ;; *) false ;; esac'
statements "--statements on a NUL byte exits 2" 2 "" nul.md

# --attributes: every requirement, live or retired, as NUL-terminated `<file>`,
# `<id>`, `live`|`retired` (its heading), its Status and its Verification
# (empty when the attribute is missing), shown here with each NUL as `|`.
attributes() {
  local name="$1" want_code="$2" want_out="$3"; shift 3
  out="$(bash "$CHECK" --attributes "$@" 2>"$tmp/err" | tr '\0' '|'; exit "${PIPESTATUS[0]}")"; code=$?; err="$(cat "$tmp/err")"
  if [ "$code" = "$want_code" ] && [ "$out" = "$want_out" ]; then
    echo "ok   - $name"
  else
    echo "FAIL - $name: exit $code, want $want_code; stdout: [$out], want [$want_out]; stderr: $err"; failed=1
  fi
}
attributes "--attributes lists live and retired requirements with Status and Verification" 0 \
  "$(printf 'mixed.md|req-aut-001|retired|retired|test: TBD|mixed.md|req-aut-003|live|approved|test: TBD|mixed.md|req-aut-004|live|approved|test: TBD|mixed.md|req-aut-005|live|approved|test: TBD|')" \
  mixed.md
{ header; cat <<'EOF'
### req-aut-010: No Verification

The system shall log.

- Status: implemented
- Rationale: Audits.
- Source: docs/stories/log.md

## Notes

- Verification: after a heading that isn't a requirement's

### req-aut-012: Out of order, no Status

The system shall order.

- Verification: test: tests/o.sh "before any Status"
- Verification: a second one is ignored
EOF
printf '### req-aut-011: Quoted name\n\nThe system shall quote.\n\n- Status:  implemented \r\n- Verification:  test: tests/a.sh "req-aut-011 says \"hi\""  \r\n'
} > attrs.md
check "attrs.md has a CR" has_cr attrs.md
attributes "--attributes: a missing Verification is empty, one before Status or with no Status is read; values are trimmed, CR dropped, quotes kept" 0 \
  "$(printf 'attrs.md|req-aut-010|live|implemented||attrs.md|req-aut-012|live||test: tests/o.sh "before any Status"|attrs.md|req-aut-011|live|implemented|test: tests/a.sh "req-aut-011 says "hi""|')" \
  attrs.md
attributes "--attributes on a heading it can't parse exits 2" 2 "" badhead1.md
attributes "--attributes on a NUL byte exits 2" 2 "" nul.md

# A Component's area file, named from the repo root or from inside the Component.
mkdir -p api/docs/requirements
cp issue.md api/docs/requirements/acc.md
expect "a Component's area file is checked" 1 'api/docs/requirements/acc.md: req-aut-001: 2 "shall"s' api/docs/requirements/acc.md
cd api/docs || exit 1
expect "and gives the same finding from inside the Component" 1 'requirements/acc.md: req-aut-001: 2 "shall"s' requirements/acc.md
cd "$tmp" || exit 1

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
