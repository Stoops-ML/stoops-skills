#!/usr/bin/env bash
# Covers: lib/trace-check.sh lib/components.pl lib/paths.sh lib/req-check.sh lib/req-reader.pl lib/test-patterns.gitignore templates/claude-md-section.md templates/requirements-readme.md
# Tests lib/trace-check.sh at its command line: each case builds a throwaway
# git repo, runs the check from its root, and compares stdout and the exit code
# (and stderr for errors).
#   bash tests/trace-check.test.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/lib/trace-check.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export GIT_CEILING_DIRECTORIES="$tmp"   # a case's repo never finds one above it
failed=0

# new_repo <name>: an empty repo with a requirements README whose Areas table
# has aut (authentication.md) and pay (payments.md), and no area files yet.
new_repo() {
  r="$tmp/$1"; mkdir -p "$r/docs/requirements"; cd "$r" || exit 1
  git init -q -b main; git config core.autocrlf false
  # Its own identity: a CI runner has none, and the cases commit.
  git config user.name t; git config user.email t@e
  cat >docs/requirements/README.md <<'EOF'
# Requirements

## File format

### req-zzz-001: An example in the format section, not an Area

## Areas

| Code | Area | File | Scope |
|---|---|---|---|
| aut | Authentication | authentication.md | Sign-in \| sign-out. |
| pay | Payments | payments.md | Paying. |

Retired area codes stay in the table, marked retired.
EOF
}
# req <area-file> <id> <status> [<verification>]: appends a live requirement to
# docs/requirements/<area-file>, or to <area-file> when it is a path;
# with no <verification> it has no Verification line.
req() {
  local f="docs/requirements/$1"
  case "$1" in */*) f="$1" ;; esac
  [ -f "$f" ] || printf '# Area\n\nScope.\n\n## Requirements\n\n' > "$f"
  printf '### %s: A requirement\n\nThe system shall work.\n\n- Status: %s\n- Rationale: Reasons.\n' "$2" "$3" >> "$f"
  [ "$#" -lt 4 ] || printf -- '- Verification: %s\n' "$4" >> "$f"
  printf -- '- Source: docs/stories/x.md\n\n' >> "$f"
}
# retired <area-file> <id> [<verification>]: appends a retired requirement.
retired() {
  local f="docs/requirements/$1"
  case "$1" in */*) f="$1" ;; esac
  [ -f "$f" ] || printf '# Area\n\nScope.\n\n## Requirements\n\n' > "$f"
  printf '### ~~%s~~: Old (retired)\n\nThe system shall not.\n\n- Status: retired\n- Rationale: Reasons.\n- Verification: %s\n- Source: docs/stories/x.md\n- Retired: replaced\n\n' \
    "$2" "${3:-test: tests/gone.sh \"gone\"}" >> "$f"
}
# file <path> <content>: writes a file (content via printf %s) and stages it.
file() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" > "$1"; git add -- "$1"; }

# expect <name> <exit-code> <stdout>: runs the check in the current repo.
# Leaves its stderr in $err.
expect() {
  local name="$1" want_code="$2" want_out="$3"
  out="$(bash "$CHECK" 2>"$tmp/err")"; code=$?; err="$(cat "$tmp/err")"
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
has_cr() { [ "$(tr -cd '\r' < "$1" | wc -c)" -gt 0 ]; }

# --- The Area table ---

new_repo paths
printf '# Requirements\n\n## Areas\n\n| Code | Area | File | Scope | Paths |\n|---|---|---|---|---|\n| aut | Authentication | authentication.md | Sign-in \\| sign-out. | /src/auth/, /bin/login.sh |\n| pay | Payments | payments.md | Paying. |  |\n' > docs/requirements/README.md
file tests/auth.test.sh '# req-aut-001 req-pay-001 req-aut-009'
req authentication.md req-aut-001 approved
req payments.md req-pay-001 approved
check "table: the README has the paths column" grep -q '| Paths |' docs/requirements/README.md
expect "table: a paths column changes nothing: each Area's IDs resolve and an unknown one doesn't" 1 \
'tests/auth.test.sh: req-aut-009: undefined'

# --- Direction 1: Verification → test ---

new_repo d1
file tests/auth.test.sh '# req-aut-001
test "req-aut-001 locks after 5 failures"
# a comment naming "req-aut-002 only in a comment"'
printf 'untracked "req-aut-004 untracked"\n' > tests/untracked.test.sh
req authentication.md req-aut-001 implemented 'test: tests/auth.test.sh "req-aut-001 locks after 5 failures"'
req authentication.md req-aut-002 approved 'test: tests/auth.test.sh "req-aut-002 only in a comment"'
req authentication.md req-aut-003 proposed 'test: tests/auth.test.sh "req-aut-003 renamed"'
req authentication.md req-aut-004 approved 'test: tests/untracked.test.sh "req-aut-004 untracked"'
req authentication.md req-aut-005 approved 'test: tests/missing.test.sh "req-aut-005"'
retired authentication.md req-aut-006 'test: tests/gone.sh "gone"'
check "d1: the untracked test file exists and holds its name" grep -q 'req-aut-004 untracked' tests/untracked.test.sh
expect "d1: a name not in the file, or a file that isn't tracked, is reported whatever the status; a comment counts; retired is skipped" 1 \
'docs/requirements/authentication.md: req-aut-003: no test "req-aut-003 renamed" in tests/auth.test.sh
docs/requirements/authentication.md: req-aut-004: tests/untracked.test.sh is not a tracked file
docs/requirements/authentication.md: req-aut-005: tests/missing.test.sh is not a tracked file'

new_repo d1quote
file tests/q.test.sh 'it("req-aut-001 says \"hi\" twice", () => {})'
req authentication.md req-aut-001 implemented 'test: tests/q.test.sh "req-aut-001 says \"hi\" twice"'
req authentication.md req-aut-002 approved 'test: tests/q.test.sh req-aut-002 unquoted'
req authentication.md req-aut-003 approved 'test: tests/q.test.sh "req-aut-003" trailing'
req authentication.md req-aut-004 approved 'test: "req-aut-004 no path"'
req authentication.md req-aut-005 approved 'test: tests/q.test.sh ""'
req authentication.md req-aut-006 approved 'test:'
expect "d1: a name holding quotes resolves; a test: line of the wrong shape is cannot parse Verification" 1 \
'docs/requirements/authentication.md: req-aut-002: cannot parse Verification
docs/requirements/authentication.md: req-aut-003: cannot parse Verification
docs/requirements/authentication.md: req-aut-004: cannot parse Verification
docs/requirements/authentication.md: req-aut-005: cannot parse Verification
docs/requirements/authentication.md: req-aut-006: cannot parse Verification'

new_repo d1list
file tests/a.test.sh 'test "req-aut-001 first"
test "req-aut-001 second"
it("req-aut-003 says \"hi\" twice", () => {})'
file tests/del.test.sh 'test "deleted"'
rm tests/del.test.sh
req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "req-aut-001 first"; tests/a.test.sh "req-aut-001 second"'
req authentication.md req-aut-002 approved 'test: tests/a.test.sh "req-aut-001 first"; tests/b.test.sh "x"; tests/del.test.sh "deleted"; tests/a.test.sh "gone two"; tests/a.test.sh "req-aut-001 second"'
req authentication.md req-aut-003 implemented 'test: tests/a.test.sh "req-aut-003 says \"hi\" twice" ;tests/a.test.sh "req-aut-001 first"  '
check "d1list: tests/del.test.sh is tracked but gone from the working tree" eval '[ -n "$(git ls-files tests/del.test.sh)" ] && [ ! -e tests/del.test.sh ]'
expect "d1: each entry of a list resolves on its own; each broken entry is one finding, in entry order" 1 \
'docs/requirements/authentication.md: req-aut-002: tests/b.test.sh is not a tracked file
docs/requirements/authentication.md: req-aut-002: tests/del.test.sh is missing from the working tree
docs/requirements/authentication.md: req-aut-002: no test "gone two" in tests/a.test.sh'

new_repo d1listbad
file tests/a.test.sh 'test "a"
test "b"'
req authentication.md req-aut-001 approved 'test: tests/a.test.sh "a";; tests/a.test.sh "b"'
req authentication.md req-aut-002 approved 'test: tests/a.test.sh "a";'
req authentication.md req-aut-003 approved 'test: tests/a.test.sh "a"; "b"'
req authentication.md req-aut-004 approved 'test: tests/a.test.sh "a"; tests/a.test.sh b'
req authentication.md req-aut-005 approved 'test: tests/a.test.sh "a"; tests/a.test.sh "b" trailing'
req authentication.md req-aut-006 approved 'test: TBD; tests/a.test.sh "a"'
req authentication.md req-aut-007 approved 'test: tests/a.test.sh "a"; TBD'
req authentication.md req-aut-008 approved 'test: tests/a.test.sh "a" ; ;'
file 'tests/semi;colon.test.sh' 'test "a"'
req authentication.md req-aut-009 approved 'test: tests/semi;colon.test.sh "a"'
check "d1listbad: the file whose path holds ; is tracked" test -n "$(git ls-files 'tests/semi;colon.test.sh')"
expect "d1: an empty entry, a trailing ;, an entry with no path or no quoted name, text after a name, TBD in a list, or a path holding ; is cannot parse Verification" 1 \
'docs/requirements/authentication.md: req-aut-001: cannot parse Verification
docs/requirements/authentication.md: req-aut-002: cannot parse Verification
docs/requirements/authentication.md: req-aut-003: cannot parse Verification
docs/requirements/authentication.md: req-aut-004: cannot parse Verification
docs/requirements/authentication.md: req-aut-005: cannot parse Verification
docs/requirements/authentication.md: req-aut-006: cannot parse Verification
docs/requirements/authentication.md: req-aut-007: cannot parse Verification
docs/requirements/authentication.md: req-aut-008: cannot parse Verification
docs/requirements/authentication.md: req-aut-009: cannot parse Verification'

# --- Direction 2: implemented → test ---

new_repo d2
file tests/ok.test.sh 'test "req-aut-001 works"'
req authentication.md req-aut-001 implemented 'test: tests/ok.test.sh "req-aut-001 works"'
req authentication.md req-aut-002 implemented 'test: TBD'
req authentication.md req-aut-003 implemented
req authentication.md req-aut-004 implemented 'TBD'
req authentication.md req-aut-005 implemented 'by looking: at it'
req authentication.md req-aut-006 implemented 'inspection: the lockout constant is 5'
req authentication.md req-aut-007 implemented 'analysis: queueing model in docs/q.md'
req authentication.md req-aut-008 implemented 'demonstration: sign in on staging'
req authentication.md req-aut-009 approved 'test: TBD'
req authentication.md req-aut-010 proposed
req authentication.md req-aut-011 approved 'by looking: at it'
retired authentication.md req-aut-012 'test: TBD'
expect "d2: implemented with test: TBD, no Verification, TBD or an unparseable method is reported; other methods and other statuses are not" 1 \
'docs/requirements/authentication.md: req-aut-002: implemented with test: TBD
docs/requirements/authentication.md: req-aut-003: implemented with no Verification
docs/requirements/authentication.md: req-aut-004: implemented with Verification: TBD
docs/requirements/authentication.md: req-aut-005: cannot parse Verification'

# --- Direction 3: test → requirement ---

new_repo d3
req authentication.md req-aut-001 approved 'test: TBD'
retired authentication.md req-aut-002 'test: TBD'
req authentication.md req-pay-003 approved 'test: TBD'   # in the wrong Area's file
req payments.md req-pay-001 implemented 'test: src/lib.py "req-pay-001 pays"'
file tests/a.test.sh 'test "req-aut-001 ok" "req-aut-002 old" "req-aut-009 typo"
test "req-xyz-001 no such area" "req-zzz-001 only in the README" "req-aut-009 again"
test "AUTH-12 is a Legacy ID" "prereq-aut-055 is not an ID" "req-pay-003 wrong file"'
file src/deep/login.spec.ts 'it("req-pay-002 nested spec", () => {})'
file src/lib.py 'def test_pays(): "req-pay-001 pays"  # req-aut-077'
printf 'test "req-aut-099"\n' > tests/new.test.sh
file docs/notes.md 'See req-aut-098.'
file docs/adr/0001-x.md 'Decided for req-aut-098.'
file docs/stories/x.md 'Story for req-aut-098.'
file .scratch/f/issues/01-x.md 'Ticket for req-aut-098.'
file src/other.py '# req-aut-097'
file docs/requirements/.drift-ignore 'src/other.py'
git add -A docs/requirements
for f in tests/new.test.sh docs/notes.md docs/adr/0001-x.md docs/stories/x.md .scratch/f/issues/01-x.md src/other.py; do
  check "d3: $f, which must not be read, cites an ID" grep -q 'req-aut-09' "$f"
done
check "d3: tests/new.test.sh is untracked" test -z "$(git ls-files tests/new.test.sh)"
expect "d3: undefined (area code or number) and retired IDs in test files are reported, each once, in tracked test files and Verification-named files only" 1 \
'src/deep/login.spec.ts: req-pay-002: undefined
src/lib.py: req-aut-077: undefined
tests/a.test.sh: req-aut-002: retired
tests/a.test.sh: req-aut-009: undefined
tests/a.test.sh: req-xyz-001: undefined
tests/a.test.sh: req-zzz-001: undefined
tests/a.test.sh: req-pay-003: undefined'

new_repo d3named
retired authentication.md req-aut-001 'test: src/old.py "old"'
file src/old.py 'def test_old(): "req-aut-404"'
expect "d3: a file named only by a retired requirement's Verification is read" 1 \
'src/old.py: req-aut-404: undefined'

new_repo d3list
retired authentication.md req-aut-001 'test: src/old.py "old"; src/older.py "older"'
req authentication.md req-aut-002 approved 'test: src/old.py "old"; src/live.py "live"'
file src/old.py 'def test_old(): "old"'
file src/older.py 'def test_older(): "older"  # req-aut-405'
file src/live.py 'def test_live(): "live"  # req-aut-406'
expect "d3: every path a list names is read, a retired requirement's later entries too" 1 \
'src/live.py: req-aut-406: undefined
src/older.py: req-aut-405: undefined'

# The Areas table spells the file Authentication.md; the file is
# authentication.md. Exact spelling, so the same result on every filesystem.
new_repo d3case
req authentication.md req-aut-001 approved 'test: TBD'
sed -i 's/| authentication.md |/| Authentication.md |/' docs/requirements/README.md
file tests/a.test.sh 'test "req-aut-001"'
check "d3case: the table spells the file with a capital" grep -q '| Authentication.md |' docs/requirements/README.md
expect "d3: a table file name differing only in case from the area file doesn't resolve" 1 \
'tests/a.test.sh: req-aut-001: undefined'

new_repo d1order
file tests/a.test.sh 'test "req-aut-001 ok"'
printf '# Area\n\n## Requirements\n\n### req-aut-001: Out of order\n\nThe system shall.\n\n- Verification: test: tests/gone.sh "x"\n- Status: implemented\n' > docs/requirements/authentication.md
expect "d1: a Verification before Status is still checked" 1 \
'docs/requirements/authentication.md: req-aut-001: tests/gone.sh is not a tracked file'

new_repo d1deleted
file tests/a.test.sh 'test "req-aut-001 ok"'
req authentication.md req-aut-001 approved 'test: tests/a.test.sh "req-aut-001 ok"'
rm tests/a.test.sh
check "d1deleted: the test file is tracked but gone from the working tree" eval '[ -n "$(git ls-files tests/a.test.sh)" ] && [ ! -e tests/a.test.sh ]'
expect "d1: a tracked test file missing from the working tree says so" 1 \
'docs/requirements/authentication.md: req-aut-001: tests/a.test.sh is missing from the working tree'

# --- Direction 4: source → requirement ---

new_repo d4
req authentication.md req-aut-001 implemented 'inspection: read it'
req authentication.md req-aut-003 approved 'test: TBD'   # live and never cited
retired authentication.md req-aut-002 'test: TBD'
req authentication.md req-pay-003 approved 'test: TBD'   # in the wrong Area's file
file src/login.py '# req-aut-001
def a(): pass  # req-aut-002 old
# req-aut-009 typo, req-xyz-001 no such area, req-zzz-001 only in the README
# req-aut-009 again, AUTH-12 is a Legacy ID, prereq-aut-055 is not an ID
# req-pay-003 wrong file'
file src/deep/other.go '// req-pay-002 nested'
file src/ignored/gen.py '# req-aut-097'
file src/test_login_helper.py '# req-aut-096 named by a test pattern, so direction 3 reads it'
file tests/a.test.sh 'test "req-aut-001 ok" "req-aut-095 test file, read once by direction 3"'
file docs/notes.md 'See req-aut-098.'
file docs/adr/0001-x.md 'Decided for req-aut-098.'
file .scratch/f/issues/01-x.md 'Ticket for req-aut-098.'
file docs/requirements/.drift-ignore 'src/ignored/'
printf '# req-aut-099 untracked\n' > src/untracked.py
printf 'ELF\0\0 req-aut-999 \0\0' > src/blob.bin; git add src/blob.bin
check "d4: src/untracked.py is untracked" test -z "$(git ls-files src/untracked.py)"
check "d4: src/blob.bin is tracked and holds req-aut-999 and a NUL" eval 'git ls-files --error-unmatch src/blob.bin >/dev/null && grep -aq req-aut-999 src/blob.bin && [ "$(tr -cd "\0" < src/blob.bin | wc -c)" -gt 0 ]'
check "d4: src/ignored/gen.py, which must not be read, cites an ID" grep -q 'req-aut-097' src/ignored/gen.py
expect "d4: undefined and retired IDs in source files are reported, each once per file; live IDs, untracked, docs/, .drift-ignore'd, binary and test files are not (a test file's line is direction 3's, not repeated)" 1 \
'src/test_login_helper.py: req-aut-096: undefined
tests/a.test.sh: req-aut-095: undefined
src/deep/other.go: req-pay-002: undefined
src/login.py: req-aut-002: retired
src/login.py: req-aut-009: undefined
src/login.py: req-xyz-001: undefined
src/login.py: req-zzz-001: undefined
src/login.py: req-pay-003: undefined'

# A source file with CRLF line endings, a .drift-ignore with CRLF, and a
# Citation on the last line with no newline.
new_repo d4crlf
req authentication.md req-aut-001 implemented 'inspection: read it'
mkdir -p src
printf '# req-aut-001\r\n# req-aut-404 stale\r\n# req-aut-405' > src/a.py; git add src/a.py
printf 'src/skip.py\r\n' > docs/requirements/.drift-ignore
file src/skip.py '# req-aut-406'
git add -A docs/requirements
check "d4crlf: src/skip.py is tracked and holds a Citation" eval 'git ls-files --error-unmatch src/skip.py >/dev/null && grep -q req-aut-406 src/skip.py'
check "d4crlf: src/a.py has CRLF line endings" has_cr src/a.py
expect "d4: a CRLF source file and a CRLF .drift-ignore give the right result" 1 \
'src/a.py: req-aut-404: undefined
src/a.py: req-aut-405: undefined'

# A test file .drift-ignore matches (a fixture) is not scanned for IDs.
new_repo d3ignored
file tests/fixtures/sample.txt 'made-up req-aut-404'
file tests/a.test.sh 'test "req-aut-405"'
file docs/requirements/.drift-ignore 'tests/fixtures/'
git add -A docs/requirements
check "d3ignored: the fixture is tracked and holds an undefined ID" eval 'git ls-files --error-unmatch tests/fixtures/sample.txt >/dev/null && grep -q req-aut-404 tests/fixtures/sample.txt'
expect "d3: a test file .drift-ignore matches is not scanned, and the others still are" 1 \
'tests/a.test.sh: req-aut-405: undefined'

new_repo d3ignorednamed
req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "a"'
file tests/a.test.sh 'test "a" "req-aut-404"'
file docs/requirements/.drift-ignore 'tests/'
git add -A docs/requirements
expect "d3: a file a Verification names is scanned even when .drift-ignore matches it" 1 \
'tests/a.test.sh: req-aut-404: undefined'

# --- Whole repo ---

new_repo clean
file tests/auth.test.sh 'test "req-aut-001 locks"
test "req-pay-001 pays"'
req authentication.md req-aut-001 implemented 'test: tests/auth.test.sh "req-aut-001 locks"'
req authentication.md req-aut-002 implemented 'inspection: read it'
req payments.md req-pay-001 approved 'test: tests/auth.test.sh "req-pay-001 pays"'
check "clean: a test cites req-pay-001" grep -q 'req-pay-001' tests/auth.test.sh
check "clean: payments.md defines req-pay-001" grep -q '^### req-pay-001' docs/requirements/payments.md
expect "a clean repo exits 0 with no output" 0 ""

new_repo several
file tests/a.test.sh 'test "req-aut-001 a" "req-aut-404"'
file tests/b_test.py 'def test_b(): "req-pay-404"'
req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "req-aut-001 renamed"'
req payments.md req-pay-001 implemented 'test: TBD'
expect "several findings across area and test files each name their own file" 1 \
'docs/requirements/authentication.md: req-aut-001: no test "req-aut-001 renamed" in tests/a.test.sh
docs/requirements/payments.md: req-pay-001: implemented with test: TBD
tests/a.test.sh: req-aut-404: undefined
tests/b_test.py: req-pay-404: undefined'

# --- Errors ---

mkdir "$tmp/norepo"; cd "$tmp/norepo" || exit 1
check "norepo: not inside a git repo" eval '! git rev-parse --git-dir >/dev/null 2>&1'
expect "not in a git repo exits 2" 2 ""
check "  with a reason on stderr" eval 'case "$err" in *"not in a git repository"*) true ;; *) false ;; esac'

new_repo noreadme
rm docs/requirements/README.md
check "noreadme: there is no README" test ! -e docs/requirements/README.md
expect "no docs/requirements/README.md exits 2" 2 ""
check "  with a reason on stderr" eval 'case "$err" in *"no docs/requirements/README.md"*) true ;; *) false ;; esac'

new_repo badhead
req authentication.md req-aut-001 implemented 'inspection: read it'
printf '### req-aut-002 No colon\n\nThe system shall.\n\n- Status: approved\n' >> docs/requirements/authentication.md
check "badhead: the area file has a heading req-check can't parse" grep -q '^### req-aut-002 No colon' docs/requirements/authentication.md
expect "an area file req-check can't parse exits 2" 2 ""
check "  with a reason naming the file on stderr" eval 'case "$err" in *authentication.md*"cannot parse requirement heading"*) true ;; *) false ;; esac'

# Markdown is prose, not source: an ID it mentions is not a Citation.
new_repo d4md
file CLAUDE.md 'Such as req-aut-003.'
file skills/x/SKILL.md '<!-- req-aut-004 -->'
file src/a.py '# req-aut-005'
expect "d4: IDs in Markdown files are not Citations, wherever the file is" 1 \
'src/a.py: req-aut-005: undefined'

# The installed templates quote example IDs, and /conform's install commit is
# trace-checked, so a repo holding just them must pass.
new_repo installed
cp "$ROOT/templates/claude-md-section.md" CLAUDE.md
cp "$ROOT/templates/claude-md-section.md" AGENTS.md
sed 's/{{AREA_ROWS}}/| cfg | Configuration | configuration.md | Settings |/' \
  "$ROOT/templates/requirements-readme.md" > docs/requirements/README.md
git add -A
check "installed: CLAUDE.md quotes an example ID" grep -Eq 'req-[a-z]{3}-[0-9]+' CLAUDE.md
expect "installed: the templates as /conform installs them have no broken trace" 0 ''

# --- Line endings ---

# lf and crlf are the same repo, but crlf's README, area file and test file
# have CRLF line endings; both give the same findings in every direction.
for le in lf crlf; do
  new_repo "$le"
  file tests/auth.test.sh 'test "req-aut-001 locks"
test "req-aut-002 old" "req-aut-404"'
  req authentication.md req-aut-001 implemented 'test: tests/auth.test.sh "req-aut-001 locks"'
  retired authentication.md req-aut-002
  req authentication.md req-aut-003 implemented 'test: tests/auth.test.sh "req-aut-003 renamed"'
  req authentication.md req-aut-004 implemented 'test: TBD'
  if [ "$le" = crlf ]; then
    for f in docs/requirements/README.md docs/requirements/authentication.md tests/auth.test.sh; do
      sed -i 's/$/\r/' "$f"
      check "crlf: $f has CRLF line endings" has_cr "$f"
    done
    git add -A
  fi
  expect "$le: findings in every direction" 1 \
'docs/requirements/authentication.md: req-aut-003: no test "req-aut-003 renamed" in tests/auth.test.sh
docs/requirements/authentication.md: req-aut-004: implemented with test: TBD
tests/auth.test.sh: req-aut-002: retired
tests/auth.test.sh: req-aut-404: undefined'
done

# --- Git trees ---

# With a tree argument the check reads that tree, never the working tree; with
# base trees too it prints only the findings no base has, and only when a file
# that can change a trace differs between the tree and the first base.

# snapshot: the index as a tree id.
snapshot() { git write-tree; }
commit() { git commit -q -m c; }
# expect_tree <name> <exit-code> <stdout> <tree>...: as expect, with trees.
expect_tree() {
  local name="$1" want_code="$2" want_out="$3"; shift 3
  out="$(bash "$CHECK" "$@" 2>"$tmp/err")"; code=$?; err="$(cat "$tmp/err")"
  if [ "$code" = "$want_code" ] && [ "$out" = "$want_out" ]; then
    echo "ok   - $name"
  else
    echo "FAIL - $name: exit $code, want $want_code; stdout: [$out], want [$want_out]; stderr: $err"; failed=1
  fi
}

new_repo tree
file tests/a.test.sh 'test "req-aut-001 a"'
file src/a.py '# req-aut-001'
req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "req-aut-001 a"'
git add -A; tree="$(snapshot)"
printf 'test "renamed" "req-aut-404"\n' > tests/a.test.sh
printf '# req-aut-405\n' > src/a.py
rm docs/requirements/README.md
check "tree: the working tree differs from the tree" eval '! git diff --quiet'
expect_tree "tree: the tree is read, not the working tree" 0 '' "$tree"
# The other way round: a broken tree is reported though the working tree is fine.
git checkout -q -- .
printf '# req-aut-405\n' > src/a.py; git add -A; broken="$(snapshot)"
printf '# req-aut-001\n' > src/a.py
expect_tree "tree: a broken tree is reported, though the working tree is fine" 1 'src/a.py: req-aut-405: undefined' "$broken"

new_repo treeall
file tests/a.test.sh 'test "req-aut-404"'
file src/a.py '# req-aut-405'
file 'src/sp ace.py' '# req-aut-406'
req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "gone"'
git add -A
expect_tree "tree: without a base every finding in every direction" 1 \
'docs/requirements/authentication.md: req-aut-001: no test "gone" in tests/a.test.sh
tests/a.test.sh: req-aut-404: undefined
src/a.py: req-aut-405: undefined
src/sp ace.py: req-aut-406: undefined' "$(snapshot)"

# A Verification naming a file that matches no test pattern.
new_repo named
file src/AuthTest.java 'void req_aut_001() {}'
file src/other.py 'x = 1'
req authentication.md req-aut-001 implemented 'test: src/AuthTest.java "req_aut_001"'
git add -A; commit; base="$(snapshot)"
git rm -q src/AuthTest.java
expect_tree "tree: removing a file only a Verification marks as a test is found" 1 \
'docs/requirements/authentication.md: req-aut-001: src/AuthTest.java is not a tracked file' "$(snapshot)" "$base"
git reset -q --hard
git mv src/AuthTest.java src/LoginTest.java
expect_tree "tree: so is renaming it" 1 \
'docs/requirements/authentication.md: req-aut-001: src/AuthTest.java is not a tracked file' "$(snapshot)" "$base"
git reset -q --hard
file src/AuthTest.java 'void renamed() {}'
expect_tree "tree: so is renaming the test inside it" 1 \
'docs/requirements/authentication.md: req-aut-001: no test "req_aut_001" in src/AuthTest.java' "$(snapshot)" "$base"

new_repo relevance
file src/a.py 'x = 1'
req authentication.md req-aut-001 implemented 'inspection: read it'
git add -A; commit; base="$(snapshot)"
file src/a.py '# req-aut-404'
check "relevance: the tree holds a stale Citation" eval 'git show "$(snapshot):src/a.py" | grep -q req-aut-404'
expect_tree "tree: a change that touches no area file, README, test or named file isn't checked" 0 '' "$(snapshot)" "$base"
file tests/a.test.sh 'test "req-aut-001"'
expect_tree "tree: once a test changes, the whole tree is checked" 1 'src/a.py: req-aut-404: undefined' "$(snapshot)" "$base"

new_repo bases
req authentication.md req-aut-001 implemented 'inspection: read it'
file tests/a.test.sh 'test "req-aut-404"'
git add -A; commit; base1="$(snapshot)"
file tests/b.test.sh 'test "req-aut-405"'
commit; base2="$(snapshot)"
git rm -q tests/b.test.sh
file tests/b.test.sh 'test "req-aut-405" "req-aut-406"'
expect_tree "tree: a finding any base has is left out" 1 'tests/b.test.sh: req-aut-406: undefined' "$(snapshot)" "$base1" "$base2"
expect_tree "tree: with one base, both new findings" 1 \
'tests/b.test.sh: req-aut-405: undefined
tests/b.test.sh: req-aut-406: undefined' "$(snapshot)" "$base1"
expect_tree "tree: a base the check can't read counts as having none" 1 \
'tests/a.test.sh: req-aut-404: undefined
tests/b.test.sh: req-aut-405: undefined
tests/b.test.sh: req-aut-406: undefined' "$(snapshot)" "$(git hash-object -t tree /dev/null)"

new_repo treeerr
file tests/a.test.sh 'test "x"'
req authentication.md req-aut-001 implemented 'inspection: read it'
printf '### req-aut-002 No colon\n' >> docs/requirements/authentication.md
git add -A
expect_tree "tree: an area file req-check can't parse exits 2" 2 '' "$(snapshot)"
check "  with a reason naming the file on stderr" eval 'case "$err" in *"docs/requirements/authentication.md:"*"cannot parse requirement heading"*) true ;; *) false ;; esac'
git rm -q --cached docs/requirements/README.md
expect_tree "tree: no README in the tree exits 2" 2 '' "$(snapshot)"
check "  with a reason on stderr" eval 'case "$err" in *"no docs/requirements/README.md"*) true ;; *) false ;; esac'
expect_tree "tree: an argument that is no tree exits 2" 2 '' 0000000000000000000000000000000000000000

# .drift-ignore comes from HEAD, so the tree being checked can't exempt itself.
new_repo ignorehead
req authentication.md req-aut-001 implemented 'inspection: read it'
file docs/requirements/.drift-ignore 'src/old.py'
git add -A; commit
file src/old.py '# req-aut-404'
file src/new.py '# req-aut-405'
file docs/requirements/.drift-ignore 'src/new.py'
expect_tree "tree: .drift-ignore is read from HEAD, not from the tree or the working tree" 1 \
'src/new.py: req-aut-405: undefined' "$(snapshot)"

# The same for test files: a fixture is exempt once HEAD's .drift-ignore says so.
new_repo ignoretest
req authentication.md req-aut-001 implemented 'inspection: read it'
file docs/requirements/.drift-ignore 'tests/fixtures/'
git add -A; commit; base="$(snapshot)"
file tests/fixtures/sample.txt 'made-up req-aut-404'
expect_tree "tree: a test file HEAD's .drift-ignore matches is not scanned" 0 '' "$(snapshot)" "$base"
file tests/new.test.sh 'test "req-aut-405"'
file docs/requirements/.drift-ignore 'tests/'
expect_tree "tree: the tree being checked can't exempt its own test files" 1 \
'tests/new.test.sh: req-aut-405: undefined' "$(snapshot)" "$base"

# The one exception: while HEAD has no requirements README, the commit installs
# the workflow, and its own .drift-ignore applies.
new_repo install
file vendor/x.py '# req-zzz-001'
git reset -q -- docs; commit; base="$(snapshot)"
git add docs
file docs/requirements/.drift-ignore 'vendor/'
expect_tree "tree: an install commit's own .drift-ignore applies" 0 '' "$(snapshot)" "$base"

new_repo installunborn
file vendor/x.py '# req-zzz-001'
file docs/requirements/.drift-ignore 'vendor/'
git add docs
expect_tree "tree: so does the one in a repo's first commit" 0 '' "$(snapshot)"

# CRLF blobs and .gitattributes give the findings the LF blobs do.
new_repo treecrlf
req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "req-aut-001 a"'
req authentication.md req-aut-002 implemented 'test: TBD'
printf '* text eol=crlf\n*.py binary\n' > .gitattributes
printf 'test "req-aut-001 a"\r\n# req-aut-404\r\n' > tests.tmp; mkdir tests; mv tests.tmp tests/a.test.sh
printf '# req-aut-405\r\n' > a.py
sed -i 's/$/\r/' docs/requirements/README.md docs/requirements/authentication.md
git add -A 2>/dev/null   # git warns that eol=crlf will rewrite the LF files
tree="$(snapshot)"
check "treecrlf: the tree's blobs are what was written" eval 'git cat-file blob "$tree:a.py" | grep -q req-aut-405'
expect_tree "tree: CRLF files and .gitattributes change no finding" 1 \
'docs/requirements/authentication.md: req-aut-002: implemented with test: TBD
tests/a.test.sh: req-aut-404: undefined
a.py: req-aut-405: undefined' "$tree"

# --- Trees: a new listed test has a live Requirement ID in its name ---

# nameless <nnn> <name> <path>: the finding for req-aut-<nnn>'s entry.
nameless() { echo "docs/requirements/authentication.md: req-aut-$1: new test \"$2\" in $3 has no live Requirement ID in its name"; }

# name_repo <name>: a repo committed with two ID-less tests, one of them
# listed. Sets $base to its tree.
name_repo() {
  new_repo "$1"
  file tests/a.test.sh 'test "old listed"
test "old unlisted"'
  req authentication.md req-aut-001 implemented 'test: tests/a.test.sh "old listed"'
  retired authentication.md req-aut-009 'test: TBD'
  git add -A; commit; base="$(snapshot)"
}

# also_new: lists one ID-less test that is new, so a case expecting only its
# finding, $only_new, shows the rule ran and let the rest through.
also_new() {
  file tests/z.test.sh 'test "truly new"'
  req authentication.md req-aut-003 implemented 'test: tests/z.test.sh "truly new"'
  git add -A
}
only_new="$(nameless 003 'truly new' tests/z.test.sh)"

name_repo names
file tests/b.test.sh 'test "brand new"'
req authentication.md req-aut-002 implemented 'test: tests/b.test.sh "brand new"'
git add -A
expect_tree "name: a new listed test with no ID is reported" 1 "$(nameless 002 'brand new' tests/b.test.sh)" "$(snapshot)" "$base"
expect_tree "name: with no base the rule isn't applied" 0 '' "$(snapshot)"
expect "name: nor in the working tree" 0 ''
expect_tree "name: a base that can't be read doesn't loosen it" 1 \
"$(nameless 001 'old listed' tests/a.test.sh)
$(nameless 002 'brand new' tests/b.test.sh)" "$(snapshot)" 0000000000000000000000000000000000000000

name_repo nameids
file tests/b.test.sh "test 'req-aut-002 a'
def test_req_aut_002_b
test 'REQ-AUT-002 c'
def test_Req_Aut_002_d
test 'req-aut-001, another requirement'
test 'req-aut-777 and req_aut_001'"
req authentication.md req-aut-002 implemented 'test: tests/b.test.sh "req-aut-002 a"; tests/b.test.sh "test_req_aut_002_b"; tests/b.test.sh "REQ-AUT-002 c"; tests/b.test.sh "test_Req_Aut_002_d"; tests/b.test.sh "req-aut-001, another requirement"; tests/b.test.sh "req-aut-777 and req_aut_001"'
git add -A
# The citation check reports the undefined hyphen ID in the test file.
expect_tree "name: a live ID in either spelling and case passes, the listing requirement's or not" 1 \
'tests/b.test.sh: req-aut-777: undefined' "$(snapshot)" "$base"

name_repo namedead
file tests/b.test.sh 'def test_req_aut_999_a
def test_req_aut_009_b
def test_req_xyz_001_c
def test_req_aut-002_d'
req authentication.md req-aut-002 implemented 'test: tests/b.test.sh "test_req_aut_999_a"; tests/b.test.sh "test_req_aut_009_b"; tests/b.test.sh "test_req_xyz_001_c"; tests/b.test.sh "test_req_aut-002_d"'
git add -A
expect_tree "name: an undefined, retired or mixed-spelling ID doesn't count" 1 \
"$(nameless 002 test_req_aut_999_a tests/b.test.sh)
$(nameless 002 test_req_aut_009_b tests/b.test.sh)
$(nameless 002 test_req_xyz_001_c tests/b.test.sh)
$(nameless 002 test_req_aut-002_d tests/b.test.sh)" "$(snapshot)" "$base"

name_repo nameold
req authentication.md req-aut-002 implemented 'test: tests/a.test.sh "old unlisted"'
also_new
expect_tree "name: an existing test, newly listed, passes" 1 "$only_new" "$(snapshot)" "$base"

name_repo nameutf8
file tests/c.test.sh 'test "-v locks — after ünlock"'
git add -A; commit; base="$(snapshot)"
req authentication.md req-aut-002 implemented 'test: tests/c.test.sh "-v locks — after ünlock"'
also_new
expect_tree "name: so does one whose name starts with - and isn't ASCII" 1 "$only_new" "$(snapshot)" "$base"

# An existing test in a file no pattern matches and no Verification named.
new_repo nameinline
file src/lib.rs 'fn inline_test() {}'
req authentication.md req-aut-001 approved 'test: TBD'
git add -A; commit; base="$(snapshot)"
sed -i 's|test: TBD|test: src/lib.rs "inline_test"|' docs/requirements/authentication.md
also_new
expect_tree "name: so does one in a file only the new entry makes a test file" 1 "$only_new" "$(snapshot)" "$base"

name_repo namesplit
git rm -q tests/a.test.sh
file tests/one.test.sh 'test "old listed"'
file tests/two.test.sh 'test "old unlisted"'
sed -i 's|tests/a.test.sh "old listed"|tests/one.test.sh "old listed"; tests/two.test.sh "old unlisted"|' docs/requirements/authentication.md
also_new
expect_tree "name: splitting a test file and updating the entries passes" 1 "$only_new" "$(snapshot)" "$base"

name_repo namecopy
file tests/b.test.sh 'test "old unlisted"'
req authentication.md req-aut-002 implemented 'test: tests/b.test.sh "old unlisted"'
also_new
expect_tree "name: a name an unchanged test file without IDs holds counts as existing" 1 "$only_new" "$(snapshot)" "$base"

name_repo namerename
file tests/a.test.sh 'test "old renamed"
test "old unlisted"'
sed -i 's/"old listed"/"old renamed"/' docs/requirements/authentication.md
git add -A
expect_tree "name: renaming an ID-less test to another ID-less name is reported" 1 \
"$(nameless 001 'old renamed' tests/a.test.sh)" "$(snapshot)" "$base"

# A name that only source, an ignored file or a doc holds isn't an existing test.
new_repo nameelsewhere
file src/app.py 'brand new'
file tests/fixtures/x.test.sh 'brand new'
file docs/notes.md 'brand new'
file docs/requirements/.drift-ignore 'tests/fixtures/'
git add -A; commit; base="$(snapshot)"
file tests/b.test.sh 'test "brand new"'
req authentication.md req-aut-002 implemented 'test: tests/b.test.sh "brand new"'
git add -A
expect_tree "name: a name only source, .drift-ignore'd files or docs hold is new" 1 \
"$(nameless 002 'brand new' tests/b.test.sh)" "$(snapshot)" "$base"
expect_tree "name: a test either base has counts as existing" 0 '' "$(snapshot)" "$base" "$(snapshot)"

new_repo nameinstall
file tests/a.test.sh 'test "other"'
git reset -q -- docs; commit; base="$(snapshot)"
file tests/b.test.sh 'test "brand new"'
req authentication.md req-aut-001 implemented 'test: tests/b.test.sh "brand new"'
git add -A
expect_tree "name: the commit that installs the workflow is exempt" 0 '' "$(snapshot)" "$base"
expect_tree "name: but not beside a base that can't be read" 1 \
"$(nameless 001 'brand new' tests/b.test.sh)" "$(snapshot)" "$base" 0000000000000000000000000000000000000000

# --- Components ---

# component <folder> <code>: a conformed Component at <folder>, whose README's
# Area table gives <code> the file <code>.md.
component() {
  mkdir -p "$1/docs/requirements"
  printf '# Requirements\n\n## Areas\n\n| Code | Area | File | Scope |\n|---|---|---|---|\n| %s | An area | %s.md | Scope. |\n' "$2" "$2" > "$1/docs/requirements/README.md"
  git add -- "$1/docs/requirements/README.md"
}
# mono_repo <name>: new_repo with a Component api/ (area acc), traced: its
# Verification path is relative to it, and the root and the Component cite
# each other's requirements.
mono_repo() {
  new_repo "$1"
  component api acc
  req authentication.md req-aut-001 implemented 'test: tests/auth.test.sh "req-aut-001 signs in"'
  req api/docs/requirements/acc.md req-acc-001 implemented 'test: tests/acc.test.sh "req-acc-001 opens"'
  file tests/auth.test.sh 'test "req-aut-001 signs in" # also req-acc-001'
  file api/tests/acc.test.sh 'test "req-acc-001 opens" # also req-aut-001'
  file api/src/acc.py '# req-acc-001 req-aut-001'
  git add -A
}

mono_repo mono
expect "component: test paths resolve from the Component, and a Citation or test cites any Component's requirement" 0 ''
cd api/src || exit 1
expect "component: the same answer from a folder inside a Component" 0 ''
cd "$r" || exit 1

mono_repo monobroken
file api/src/acc.py '# req-acc-009 req-aut-001'
req api/docs/requirements/acc.md req-acc-002 approved 'test: tests/gone.test.sh "req-acc-002"'
req api/docs/requirements/acc.md req-acc-003 approved 'test: api/tests/acc.test.sh "req-acc-001 opens"'
broken='api/docs/requirements/acc.md: req-acc-002: api/tests/gone.test.sh is not a tracked file
api/docs/requirements/acc.md: req-acc-003: api/api/tests/acc.test.sh is not a tracked file
api/src/acc.py: req-acc-009: undefined'
expect "component: a Component's broken traces are found, its paths read from the Component" 1 "$broken"
cd api || exit 1
expect "component: and the same ones from inside the Component" 1 "$broken"
cd "$r" || exit 1

mono_repo twice
component web web
req web/docs/requirements/web.md req-aut-001 approved
req web/docs/requirements/web.md req-acc-001 approved
retired api/docs/requirements/acc.md req-web-001
req web/docs/requirements/web.md req-web-001 approved
git add -A
expect "component: a Requirement ID defined in two Components is a finding naming both" 1 \
'api/docs/requirements/acc.md: req-acc-001: also defined in web/docs/requirements/web.md
docs/requirements/authentication.md: req-aut-001: also defined in web/docs/requirements/web.md
api/docs/requirements/acc.md: req-web-001: also defined in web/docs/requirements/web.md'

mono_repo exempt
component api/nested nst
for f in .scratch/x.py api/.scratch/x.py lib/deep/.scratch/x.py docs/x.py api/docs/x.py api/nested/docs/x.py \
  api/src/docs/x.py other/docs/x.py; do file "$f" '# req-acc-009'; done
expect "component: .scratch/ at any depth and each conformed Component's docs/ are not read for Citations" 1 \
'api/src/docs/x.py: req-acc-009: undefined
other/docs/x.py: req-acc-009: undefined'

mono_repo ignore
component web web
component api/nested nst
file docs/requirements/.drift-ignore 'rootgen/'
file api/docs/requirements/.drift-ignore '/gen/'
for f in api/gen/x.py gen/x.py web/gen/x.py api/nested/gen/x.py api/rootgen/x.py; do file "$f" '# req-acc-009'; done
file api/gen/x.test.sh '# req-acc-008'
ignored='api/nested/gen/x.py: req-acc-009: undefined
gen/x.py: req-acc-009: undefined
web/gen/x.py: req-acc-009: undefined'
expect "component: a Component's drift ignore file applies to its own files, relative to it" 1 "$ignored"
commit; tree="$(snapshot)"
file api/docs/requirements/.drift-ignore '/gen/
/src/'
file api/src/acc.py '# req-acc-007'
file web/docs/requirements/.drift-ignore '/gen/'
expect_tree "component: on a tree, each Component's drift ignore file is read from HEAD" 1 \
"api/nested/gen/x.py: req-acc-009: undefined
api/src/acc.py: req-acc-007: undefined
gen/x.py: req-acc-009: undefined
web/gen/x.py: req-acc-009: undefined" "$(snapshot)"

mono_repo monotree
commit; base="$(snapshot)"
expect_tree "component: a traced monorepo's tree is clean" 0 '' "$base" "$base"
git mv api/tests/acc.test.sh api/tests/open.test.sh
expect_tree "component: moving a test a Component's Verification names is checked and found" 1 \
'api/docs/requirements/acc.md: req-acc-001: api/tests/acc.test.sh is not a tracked file' "$(snapshot)" "$base"
git reset -q --hard
file api/tests/plain.sh 'x'
req api/docs/requirements/acc.md req-acc-002 approved 'test: tests/plain.sh "x"'
git add -A; commit; base="$(snapshot)"
git rm -q api/tests/plain.sh
expect_tree "component: so is removing one that only a Verification makes a test" 1 \
'api/docs/requirements/acc.md: req-acc-002: api/tests/plain.sh is not a tracked file' "$(snapshot)" "$base"
git reset -q --hard
req api/docs/requirements/acc.md req-acc-003 approved 'test: tests/new.test.sh "nameless"'
file api/tests/new.test.sh 'test "nameless"'
git add -A
expect_tree "component: a new test listed by a Component needs an ID in its name" 1 \
'api/docs/requirements/acc.md: req-acc-003: new test "nameless" in api/tests/new.test.sh has no live Requirement ID in its name' "$(snapshot)" "$base"
git reset -q --hard
git rm -q api/docs/requirements/README.md
expect_tree "component: dropping a Component's README is checked" 1 \
'api/tests/acc.test.sh: req-acc-001: undefined
tests/auth.test.sh: req-acc-001: undefined
api/src/acc.py: req-acc-001: undefined' "$(snapshot)" "$base"

mono_repo dotdot
component api/nested nst
file shared/check.sh '# req-acc-009'
req api/docs/requirements/acc.md req-acc-002 approved 'test: ../shared/check.sh "req-acc-009"'
req api/nested/docs/requirements/nst.md req-nst-001 approved 'test: ../../tests/auth.test.sh "req-aut-001 signs in"; ../tests/../tests/acc.test.sh "req-acc-001 opens"'
req authentication.md req-aut-002 approved 'test: api/../tests/auth.test.sh "req-aut-001 signs in"'
git add -A
expect "dotdot: a test: path reaches out of its folder, and the file it names is a test file" 1 \
'shared/check.sh: req-acc-009: undefined'
file shared/check.sh 'req-acc-001'
req api/docs/requirements/acc.md req-acc-003 approved 'test: ../shared/check.sh "no such"; ../../outside.sh "x"; ../../dotdot/tests/auth.test.sh "x"'
git add -A
expect "dotdot: a finding names the resolved path, and a path that leaves the repo resolves to nothing" 1 \
'api/docs/requirements/acc.md: req-acc-002: no test "req-acc-009" in shared/check.sh
api/docs/requirements/acc.md: req-acc-003: no test "no such" in shared/check.sh
api/docs/requirements/acc.md: req-acc-003: api/../../outside.sh is not a tracked file
api/docs/requirements/acc.md: req-acc-003: api/../../dotdot/tests/auth.test.sh is not a tracked file'

mono_repo dotdottree
component web web
# Neither file is a test by its name: only the Verification makes them matter.
file web/checks/open.sh 'open'
file shared/x.sh 'shared'
req api/docs/requirements/acc.md req-acc-002 approved 'test: ../web/checks/open.sh "open"'
req api/docs/requirements/acc.md req-acc-003 approved 'test: ../shared/x.sh "shared"'
git add -A; commit; base="$(snapshot)"
expect_tree "dotdot: on a tree, the paths resolve" 0 '' "$base" "$base"
git rm -q web/checks/open.sh
expect_tree "dotdot: removing a file named in another Component is checked" 1 \
'api/docs/requirements/acc.md: req-acc-002: web/checks/open.sh is not a tracked file' "$(snapshot)" "$base"
git reset -q --hard
git rm -q shared/x.sh
expect_tree "dotdot: and one named in no Component" 1 \
'api/docs/requirements/acc.md: req-acc-003: shared/x.sh is not a tracked file' "$(snapshot)" "$base"
git reset -q --hard
req api/docs/requirements/acc.md req-acc-004 approved 'test: ../web/checks/open.sh "open"'
git add -A
expect_tree "dotdot: a test already in a file a base names needs no new ID" 0 '' "$(snapshot)" "$base"

mono_repo badtable
printf '# Requirements\n\nno table\n' > api/docs/requirements/README.md
git add -A
expect "component: a Component table that can't be parsed is an error" 2 ''
check "  and names its README on stderr" eval 'case "$err" in *"api/docs/requirements/README.md: "*) true ;; *) false ;; esac'

# --- Invocation ---

# Only Windows names the script with backslashes; elsewhere this is the path as
# usual.
CHECK="$ROOT/lib/trace-check.sh"
! command -v cygpath >/dev/null 2>&1 || CHECK="$(cygpath -w "$CHECK")"
new_repo backslashes
expect "invocation: a script path with backslashes finds its lib files" 0 ''

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
