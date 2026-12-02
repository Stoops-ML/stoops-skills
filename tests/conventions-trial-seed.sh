#!/usr/bin/env bash
# Seeds the faults for the /code-review part of the conventions trial: a branch
# `seeded` off the current HEAD of a conformed scratch repo, one fault per
# commit, against an area file with the code `aut` and a `login.py` that has
# `LOCK_THRESHOLD = 5` and `def login(user, pw, store):` (the repo from the
# ticket 08 trial). Review the range <old HEAD>..seeded afterwards; every
# fault below should be raised.
#   bash tests/conventions-trial-seed.sh <scratch-repo>
# Faults: a behaviour change under an "unchanged" trailer; code for a proposed
# requirement; an approved requirement never implemented; an implemented test
# requirement with no test; an implemented requirement with a leftover TBD; a
# malformed requirement; a duplicate; a contradiction; a requirement whose
# Source names a stories file that does not exist.

set -eu
repo="${1:?usage: conventions-trial-seed.sh <scratch-repo>}"
cd "$repo"
G="git -c user.name=trial -c user.email=trial@example.com"
A=docs/requirements/authentication.md
SPEC=.scratch/lockout-reset/spec.md
if git rev-parse -q --verify refs/heads/seeded >/dev/null; then
  echo "branch 'seeded' already exists (maybe from an older seed): git switch main && git branch -D seeded, then rerun" >&2
  exit 1
fi
$G switch -q -c seeded

req() { # id title statement status rationale verification
  printf '\n### %s: %s\n\n%s\n\n- Status: %s\n- Rationale: %s\n- Verification: %s\n- Source: %s\n' "$1" "$2" "$3" "$4" "$5" "$6" "$SPEC" >> "$A"
}

perl -pi -e 's/LOCK_THRESHOLD = 5/LOCK_THRESHOLD = 6/' src/auth/login.py
git add -A
$G commit -q -m "Tune lock constant

Requirements: unchanged — constant tuning only"

req req-aut-007 "Locked message" 'When sign-in is refused because the account is locked, the system shall tell the user to try again later.' proposed 'Users need to know what to do next.' 'test: TBD'
perl -pi -e 's/raise PermissionError\("account locked"\)/raise PermissionError("account locked; try again later")/' src/auth/login.py
git add -A
$G commit -q -m "Say when to retry (req-aut-007)"

req req-aut-008 "Lock expiry" 'When 30 minutes pass after the last failure, the system shall unlock the account.' approved 'Locks must not be permanent.' 'test: TBD'
git add -A
$G commit -q -m "Approve lock expiry (req-aut-008)"

req req-aut-009 "Trim user name" 'When a user name has surrounding spaces, the system shall ignore them.' implemented 'Pasted names often carry spaces.' 'test: tests/test_auth.py "req-aut-009 trims user name"'
perl -0pi -e 's/(def login\(user, pw, store\):\n)/$1    user = user.strip()\n/' src/auth/login.py
git add -A
$G commit -q -m "Trim user names (req-aut-009)"

req req-aut-010 "Count failures per user" 'When a failure is recorded, the system shall count it against that user only.' implemented 'Failures of one user must not lock others.' 'test: TBD'
printf '\n\ndef test_req_aut_010_failures_per_user():  # req-aut-010 failures per user\n    s = Store(ok=False)\n    login("a", "bad", s)\n    assert s.n == 1\n' >> tests/test_auth.py
git add -A
$G commit -q -m "Count failures per user (req-aut-010)"

req req-aut-011 "Lockout" 'The system lock accounts and it will notify support and shall wait.' approved 'Lockout locks accounts.' 'test: TBD'
req req-aut-012 "Forget failures" "When a user signs in with a correct password, the system shall clear that user's recorded failures." approved 'Old typos should not count towards a lock.' 'test: TBD'
req req-aut-013 "Lock at three" 'When a user has 3 or more recorded sign-in failures, the system shall refuse sign-in.' approved 'Slows guessing.' 'test: TBD'
git add -A
$G commit -q -m "Approve more lockout requirements"

SPEC=.scratch/missing/stories.md req req-aut-014 "Lockout notice" 'When an account becomes locked, the system shall record the time of the lock.' approved 'Support needs to know when a lock began.' 'test: TBD'
git add -A
$G commit -q -m "Approve lock time (req-aut-014)"
git log --oneline | head -7
