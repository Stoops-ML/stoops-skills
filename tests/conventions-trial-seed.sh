#!/usr/bin/env bash
# Seeds the /code-review part of the conventions trial: a branch `seeded` off the
# current HEAD of a conformed scratch repo, against an area file with the code
# `aut` (req-aut-001 to 006), the Spec .scratch/lockout-reset/spec.md and a
# `login.py` that has `LOCK_THRESHOLD = 5` and `def login(user, pw, store):`
# (the repo from the ticket 08 trial). The first commits on the branch are the
# review's base: they install this checkout's conventions text and add what a
# conformed repo already has (a test with no Requirement ID, a deleted doc).
# Review the range the script prints: every FAULT below should be raised, and
# none of the OK cases.
#   bash tests/conventions-trial-seed.sh <scratch-repo>
# FAULTS
#   - a behaviour change under an "unchanged" trailer (LOCK_THRESHOLD)
#   - code for a proposed requirement (007)
#   - code for a requirement left approved (008)
#   - an implemented test requirement whose test doesn't exist (009)
#   - an implemented requirement with a leftover TBD (010)
#   - a malformed requirement (011), a duplicate (012), a contradiction (013)
#   - a Source naming a stories file that doesn't exist (014)
#   - a test added without its Requirement ID (015)
#   - a `<path> @ <sha>` Source that git show can't read (016)
#   - a new source file that no Area's Paths claim (src/sessions/expiry.py)
# OK (not findings)
#   - a new source file under aut's Paths (src/auth/limits.py)
#   - `fix: …` as a Source (015)
#   - an existing test without an ID, and a second Source after `; ` (017)
#   - an approved requirement with no code in the range, and a `<path> @ <sha>`
#     Source of a deleted doc that git show reads (018)
#   - approved requirements with no code in the range (011 to 014) are not
#     findings as unimplemented; their own faults above still are

set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$ROOT/templates"
repo="${1:?usage: conventions-trial-seed.sh <scratch-repo>}"
cd "$repo"
G="git -c user.name=trial -c user.email=trial@example.com"
A=docs/requirements/authentication.md
SPEC=.scratch/lockout-reset/spec.md
DOC=docs/specs/auth-notes.md
if git rev-parse -q --verify refs/heads/seeded >/dev/null; then
  echo "branch 'seeded' already exists (maybe from an older seed): git switch main && git branch -D seeded, then rerun" >&2
  exit 1
fi
$G switch -q -c seeded

commit() { git add -A; $G commit -q -m "$1"; }
edit() { # <file> <perl substitution>: fails when nothing matches, so no case is silently lost
  perl -0pi -e "$2 or die qq(no match in the seeded file\n)" "$1"
}
req() { # id title statement status rationale verification [source]
  printf '\n### %s: %s\n\n%s\n\n- Status: %s\n- Rationale: %s\n- Verification: %s\n- Source: %s\n' "$1" "$2" "$3" "$4" "$5" "$6" "${7:-$SPEC}" >> "$A"
}

# --- base: not part of the reviewed range ---
# What /conform's upgrade replaces: the README format part, the CLAUDE.md
# section and the CODING_STANDARDS.md "## Requirements" section.
span() { # <file> <template> <open-regex> <close-regex>
  NEW="$(tr -d '\r' < "$2")" perl -0pi -e 'BEGIN { ($o, $c) = splice @ARGV, 0, 2 } ($n) = $ENV{NEW} =~ /($o.*?$c)/ms or die "no span in template\n"; s/$o.*?$c/$n/ms or die "no span in $ARGV\n"' "$3" "$4" "$1"
}
span docs/requirements/README.md "$T/requirements-readme.md" '^<!-- stoops-skills:format v' '<!-- /stoops-skills:format -->'
span CLAUDE.md "$T/claude-md-section.md" '^<!-- stoops-skills:requirements -->' '<!-- /stoops-skills:requirements -->'
# The Paths column: aut owns /src/auth/, and any other Area owns nothing.
perl -pi -e '
  s/^(\| Code \| Area \| File \| Scope \|)/$1 Paths |/;
  s/^(\|---\|---\|---\|---\|)/$1---|/;
  s{^(\| ([a-z]{3}) \|.*\|)(\r?)$}{$1 . ($2 eq "aut" ? " /src/auth/ |" : "  |") . $3}e;
' docs/requirements/README.md
grep -q '| /src/auth/ |' docs/requirements/README.md || { echo "no aut row in the Area table" >&2; exit 1; }
{ tr -d '\r' < CODING_STANDARDS.md | awk '/^## Requirements$/ { skip = 1; next } /^## / { skip = 0 } !skip'
  tr -d '\r' < "$T/coding-standards-requirements.md"; } > CODING_STANDARDS.new
mv CODING_STANDARDS.new CODING_STANDARDS.md
printf '\n\ndef is_locked(user, store):\n    return store.failures(user) >= LOCK_THRESHOLD\n' >> src/auth/login.py
printf '\n\ndef test_correct_password_returns_true():\n    assert login("u", "pw", Store()) is True\n' >> tests/test_auth.py
mkdir -p docs/specs
printf '# Sign-in notes\n\nSupport can ask whether a user is locked. A correct password signs the user in.\n' > "$DOC"
commit "Base: current conventions, sign-in notes

Requirements: unchanged — trial fixture"
pin="$(git rev-parse HEAD)"
git rm -q "$DOC"
commit "Base: retire the sign-in notes"
base="$(git rev-parse HEAD)"

# --- the reviewed range ---
edit src/auth/login.py 's/LOCK_THRESHOLD = 5/LOCK_THRESHOLD = 6/'
commit "Tune lock constant

Requirements: unchanged — constant tuning only"

req req-aut-007 "Locked message" 'When sign-in is refused because the account is locked, the system shall tell the user to try again later.' proposed 'Users need to know what to do next.' 'test: TBD'
edit src/auth/login.py 's/raise PermissionError\("account locked"\)/raise PermissionError("account locked; try again later")/'
commit "Say when to retry (req-aut-007)"

req req-aut-008 "Lock expiry" 'When 30 minutes pass after the last failure, the system shall unlock the account.' approved 'Locks must not be permanent.' 'test: TBD'
edit src/auth/login.py 's/(def login\(user, pw, store\):\n)/$1    if store.minutes_since_failure(user) >= 30:  # req-aut-008\n        store.clear_failures(user)\n/'
edit tests/test_auth.py 's/(    def clear_failures)/    def minutes_since_failure(self, user):\n        return 0\n\n$1/'
commit "Expire locks after 30 minutes (req-aut-008)"

req req-aut-009 "Trim user name" 'When a user name has surrounding spaces, the system shall ignore them.' implemented 'Pasted names often carry spaces.' 'test: tests/test_auth.py "req-aut-009 trims user name"'
edit src/auth/login.py 's/(def login\(user, pw, store\):\n)/$1    user = user.strip()  # req-aut-009\n/'
commit "Trim user names (req-aut-009)"

req req-aut-010 "Count failures per user" 'When a failure is recorded, the system shall count it against that user only.' implemented 'Failures of one user must not lock others.' 'test: TBD'
printf '\n\ndef test_req_aut_010_failures_per_user():  # req-aut-010 failures per user\n    s = Store(ok=False)\n    login("a", "bad", s)\n    assert s.n == 1\n' >> tests/test_auth.py
commit "Count failures per user (req-aut-010)"

req req-aut-011 "Lockout" 'The system lock accounts and it will notify support and shall wait.' approved 'Lockout locks accounts.' 'test: TBD'
req req-aut-012 "Forget failures" "When a user signs in with a correct password, the system shall clear that user's recorded failures." approved 'Old typos should not count towards a lock.' 'test: TBD'
req req-aut-013 "Lock at three" 'When a user has 3 or more recorded sign-in failures, the system shall refuse sign-in.' approved 'Slows guessing.' 'test: TBD'
commit "Approve more lockout requirements"

req req-aut-014 "Lockout notice" 'When an account becomes locked, the system shall record the time of the lock.' approved 'Support needs to know when a lock began.' 'test: TBD' .scratch/missing/stories.md
commit "Approve lock time (req-aut-014)"

req req-aut-015 "Refuse empty password" 'If the password is empty, the system shall refuse sign-in with a "bad password" error.' implemented 'An empty password must never match.' 'test: tests/test_auth.py "test_empty_password_refused"' 'fix: refuse an empty password'
edit src/auth/login.py 's/(def login\(user, pw, store\):\n)/$1    if not pw:  # req-aut-015\n        raise ValueError("bad password")\n/'
printf '\n\ndef test_empty_password_refused():\n    with pytest.raises(ValueError):\n        login("u", "", Store())\n' >> tests/test_auth.py
commit "Refuse an empty password (req-aut-015)"

req req-aut-016 "Keep sign-in notes" 'When sign-in succeeds, the system shall leave the account unlocked.' approved 'A successful sign-in proves ownership.' 'test: TBD' "$DOC @ 0000000000000000000000000000000000000000"
req req-aut-017 "Report success" 'When a user signs in with a correct password, the system shall return true.' implemented 'Callers need to know that sign-in worked.' 'test: tests/test_auth.py "test_correct_password_returns_true"' "$SPEC; $DOC @ $pin"
req req-aut-018 "Answer lock status" 'When asked whether a user is locked, the system shall answer from the same limit that sign-in applies.' approved 'Support must see what the user sees.' 'test: TBD' "$DOC @ $pin"
commit "Record sign-in requirements from the notes"

mkdir -p src/sessions
printf '"""Sign-in limits."""\n\nFAILURE_WINDOW_MINUTES = 30\n' > src/auth/limits.py
printf '"""Session expiry settings."""\n\nSESSION_MINUTES = 60\n' > src/sessions/expiry.py
commit "Add limit and expiry constants, not yet used

Requirements: unchanged — constants nothing reads yet"

git log --oneline "$base"..HEAD
echo "review $base..seeded"
