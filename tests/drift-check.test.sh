#!/usr/bin/env bash
# Tests for the drift check hook (hooks/drift-check.sh).
#
# Each case builds a throwaway git repo, pipes the PreToolUse JSON Claude Code
# sends for a tool_input.command into the hook with that repo as the working
# directory, and asserts allow or deny plus the deny message.
#
# Runs under Git Bash (or any bash) with only bash, perl and git. A full run
# takes a few minutes on Windows; pass text to run only the cases whose names
# contain it:
#   bash tests/drift-check.test.sh
#   bash tests/drift-check.test.sh drift-ignore
#
# Each case is `if case_start "<name>"; then … case_end; fi`, so a case the
# filter skips costs nothing.
#
# On Windows the throwaway repos sit on a case-insensitive filesystem: a path
# that differs only in case from an existing directory (Docs/ beside docs/)
# folds into it, so case-sensitivity cases must use paths that don't collide.

set -u

FILTER="${1:-}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$ROOT/hooks/drift-check.sh"
HOOKS_JSON="$ROOT/hooks/hooks.json"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PASSED=0
FAILED=0
SKIPPED=0
CURRENT=""
CASE_FAILED=0

# --- harness -----------------------------------------------------------------

# Start a case: a fresh repo with one commit, as the current directory.
# Returns 1, doing nothing, when the name doesn't contain FILTER.
case_start() {
  if [[ "$1" != *"$FILTER"* ]]; then
    SKIPPED=$((SKIPPED + 1))
    return 1
  fi
  CURRENT="$1"
  CASE_FAILED=0
  REPO="$WORK/repo-$((PASSED + FAILED))"
  mkdir -p "$REPO"
  cd "$REPO" || exit 1
  git init -q
  git config user.email test@example.com
  git config user.name Test
  git config commit.gpgsign false
  git config core.autocrlf false
  echo seed > seed.txt
  git add seed.txt
  git commit -q -m seed
}

case_end() {
  cd "$WORK" || exit 1
  if [ "$CASE_FAILED" -eq 0 ]; then
    PASSED=$((PASSED + 1))
    echo "ok   - $CURRENT"
  else
    FAILED=$((FAILED + 1))
    echo "FAIL - $CURRENT"
  fi
}

fail() {
  CASE_FAILED=1
  echo "       $*"
}

# Mark the current repo as having adopted the workflow.
adopt() {
  mkdir -p docs/requirements
  echo '# Requirements' > docs/requirements/README.md
  git add docs/requirements/README.md
  git commit -q -m 'Adopt requirements'
}

# Write a file and stage it.
stage() {
  local path
  for path in "$@"; do
    mkdir -p "$(dirname "$path")"
    echo "change $RANDOM" >> "$path"
    git add "$path"
  done
}

# Run the hook as Claude Code would for tool $1 with command $2.
# Sets HOOK_STATUS, HOOK_STDOUT, DECISION (allow|deny) and REASON.
run_hook() {
  local tool="$1" command="$2" input cwd
  # Claude Code sends a native path: C:\Users\... on Windows.
  cwd="$(pwd)"
  if command -v cygpath >/dev/null 2>&1; then cwd="$(cygpath -w "$cwd")"; fi
  input="$(TOOL="$tool" COMMAND="$command" CWD="$cwd" perl -MJSON::PP -e '
    binmode STDOUT, ":encoding(UTF-8)";
    use Encode qw(decode);
    print JSON::PP->new->canonical->encode({
      session_id      => "test",
      cwd             => decode("UTF-8", $ENV{CWD}),
      hook_event_name => "PreToolUse",
      tool_name       => $ENV{TOOL},
      tool_input      => { command => decode("UTF-8", $ENV{COMMAND}), description => "test" },
    });
  ')"
  HOOK_STDOUT="$(printf '%s' "$input" | bash "$HOOK")"
  HOOK_STATUS=$?
  decode_output
}

decode_output() {
  DECISION=allow
  REASON=""
  if [ -n "$HOOK_STDOUT" ]; then
    # Line 1: the decision. The rest: the reason.
    local decoded
    decoded="$(printf '%s' "$HOOK_STDOUT" | perl -MJSON::PP -e '
      binmode STDOUT, ":encoding(UTF-8)";
      local $/; my $o = JSON::PP->new->utf8->decode(<STDIN>)->{hookSpecificOutput};
      print $o->{permissionDecision} // "unknown", "\n", $o->{permissionDecisionReason} // "";
    ')"
    DECISION="${decoded%%$'\n'*}"
    REASON="${decoded#*$'\n'}"
  fi
}

assert_allow() {
  if [ "$HOOK_STATUS" -ne 0 ]; then fail "expected allow, hook exited $HOOK_STATUS"; return; fi
  if [ -n "$HOOK_STDOUT" ]; then fail "expected silent allow, got: $HOOK_STDOUT"; fi
}

# assert_deny <expected full message>
assert_deny() {
  if [ "$HOOK_STATUS" -ne 0 ]; then fail "expected deny, hook exited $HOOK_STATUS"; return; fi
  if [ "$DECISION" != deny ]; then fail "expected deny, got $DECISION"; return; fi
  if [ "$REASON" != "$1" ]; then
    fail "wrong deny message"
    fail "  expected: $1"
    fail "  actual:   $REASON"
  fi
}

deny_1() {
  echo "Drift check: this commit changes source files ($1) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged — <reason>\"."
}

# Write docs/requirements/.drift-ignore with the lines given, and commit it.
drift_ignore() {
  printf '%s\n' "$@" > docs/requirements/.drift-ignore
  git add docs/requirements/.drift-ignore
  git commit -q -m 'Add .drift-ignore'
}

# --- cases -------------------------------------------------------------------

for TOOL in Bash PowerShell; do

  if case_start "$TOOL: no docs/requirements/README.md means everything passes, silently"; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: a source file without an area file is denied with message 1"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: the same commit passes when it also stages an area file"; then
    adopt
    stage src/app.ts docs/requirements/auth.md
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: the same commit passes when its message ends with the trailer"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: a single-quoted message with the trailer passes"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" "git commit -m 'Rename helper

Requirements: unchanged — pure rename, no behaviour'"
    assert_allow
    case_end
  fi

  if case_start "$TOOL: the README alone is not an area file"; then
    adopt
    stage src/app.ts docs/requirements/README.md
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  for COMMAND in 'git merge feature' 'git rebase main' 'git cherry-pick abc123' 'git revert HEAD' 'git status' 'ls -la' 'echo git commit'; do
    if case_start "$TOOL: \`$COMMAND\` passes"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_allow
      case_end
    fi
  done

  if case_start "$TOOL: \`git -C <dir> commit\` checks that repo"; then
    adopt
    stage src/app.ts
    REPO_DIR="$(pwd)"
    cd "$WORK" || exit 1
    run_hook "$TOOL" "git -C '$REPO_DIR' commit -m \"Add app\""
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: a hook crash exits non-zero instead of allowing"; then
    adopt
    stage src/app.ts
    HOOK_STDOUT="$(printf '{"tool_name": "%s", not json' "$TOOL" | bash "$HOOK" 2>/dev/null)"
    HOOK_STATUS=$?
    if [ "$HOOK_STATUS" -eq 0 ]; then fail "expected a non-zero exit on malformed input"; fi
    case_end
  fi

done

# Each default exempt pattern group: a commit staging only these passes.
EXEMPT_TESTS=(test/a.py tests/a.py src/__tests__/a.ts src/a.test.ts src/a.spec.js pkg/a_test.go src/test_a.py)
EXEMPT_LOCKFILES=(Gemfile.lock package-lock.json pnpm-lock.yaml uv.lock Cargo.lock go.sum)
EXEMPT_DOCS=(README.md src/notes.md docs/guide.html docs/img/a.png .scratch/x/issue.txt)
EXEMPT_PLUMBING=(.gitignore src/.gitignore .gitattributes .editorconfig .github/workflows/ci.yml .claude/settings.json LICENSE LICENSE-MIT)
for GROUP in TESTS LOCKFILES DOCS PLUMBING; do
  declare -n FILES="EXEMPT_$GROUP"
  if case_start "exempt ${GROUP,,}: a commit staging only ${FILES[*]} passes without a trailer"; then
    adopt
    stage "${FILES[@]}"
    run_hook Bash 'git commit -m "Tidy"'
    assert_allow
    case_end
  fi
  unset -n FILES
done

if case_start "exempt files are left out of the deny message"; then
  adopt
  stage src/app.ts tests/app.test.ts README.md
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/app.ts')"
  case_end
fi

if case_start "anchored defaults only match at the root: src/docs/ and src/.github/ are checked"; then
  adopt
  stage src/docs/a.ts src/.github/b.ts
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/.github/b.ts, src/docs/a.ts')"
  case_end
fi

if case_start "manifests are not exempt: package.json and pyproject.toml are checked"; then
  adopt
  stage package.json pyproject.toml
  run_hook Bash 'git commit -m "Bump deps"'
  assert_deny "$(deny_1 'package.json, pyproject.toml')"
  case_end
fi

if case_start ".drift-ignore patterns exempt more files"; then
  adopt
  drift_ignore '# Generated' '' 'src/generated/' '*.pb.go' 'vendor/**'
  stage src/generated/api.ts pkg/api.pb.go vendor/lib/a.js
  run_hook Bash 'git commit -m "Regenerate"'
  assert_allow
  case_end
fi

if case_start ".drift-ignore negation re-includes a file its own patterns exempted"; then
  adopt
  drift_ignore 'vendor/*' '!vendor/patched.js'
  stage vendor/a.js vendor/patched.js
  run_hook Bash 'git commit -m "Patch vendor"'
  assert_deny "$(deny_1 'vendor/patched.js')"
  case_end
fi

if case_start ".drift-ignore can't replace the defaults: a negated default stays exempt"; then
  adopt
  drift_ignore '!tests/' '!*.md' '!*.lock'
  stage tests/a.py src/notes.md Gemfile.lock
  run_hook Bash 'git commit -m "Tidy"'
  assert_allow
  case_end
fi

if case_start "a missing .drift-ignore means defaults only"; then
  adopt
  stage tests/a.py src/generated/api.ts
  run_hook Bash 'git commit -m "Regenerate"'
  assert_deny "$(deny_1 'src/generated/api.ts')"
  case_end
fi

if case_start "paths in the conform pending-areas block don't trigger the check"; then
  adopt
  drift_ignore '# Generated' 'src/generated/' '' '# conform: pending areas' 'src/billing/' 'src/reports/'
  stage src/billing/invoice.ts src/reports/monthly.ts
  run_hook Bash 'git commit -m "Fix invoice"'
  assert_allow
  stage src/auth/login.ts
  run_hook Bash 'git commit -m "Fix invoice and login"'
  assert_deny "$(deny_1 'src/auth/login.ts')"
  case_end
fi

if case_start "the deny message names at most two files, then +N more"; then
  adopt
  stage src/a.ts src/b.ts src/c.ts src/d.ts src/e.ts tests/a.test.ts
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/a.ts, src/b.ts, +3 more')"
  case_end
fi

if case_start "a commit can't exempt its own files: .drift-ignore is read from HEAD"; then
  adopt
  printf '*\n' > docs/requirements/.drift-ignore
  git add docs/requirements/.drift-ignore
  stage src/app.ts
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/app.ts')"
  case_end
fi

if case_start "exempt patterns match case-sensitively on every OS"; then
  adopt
  stage Tests/a.py license.ts src/NOTES.MD
  run_hook Bash 'git commit -m "Add handler"'
  assert_deny "$(deny_1 'Tests/a.py, license.ts, +1 more')"
  case_end
fi

if case_start "hooks.json registers the hook for Bash|PowerShell and blocks on failure"; then
  HOOK_ENTRY="$(perl -MJSON::PP -e '
    local $/; open my $f, "<", $ARGV[0] or die; my $j = decode_json(<$f>);
    for my $m (@{ $j->{hooks}{PreToolUse} || [] }) {
      for my $h (@{ $m->{hooks} || [] }) {
        next unless ($h->{command} // "") =~ /drift-check\.sh/;
        print join "|", $m->{matcher}, $h->{type}, $h->{onFailure} // "";
      }
    }
  ' "$HOOKS_JSON")"
  if [ "$HOOK_ENTRY" != "Bash|PowerShell|command|block" ]; then
    fail "expected matcher Bash|PowerShell, type command, onFailure block; got: $HOOK_ENTRY"
  fi
  case_end
fi

if case_start "no git hook is installed: human commits are untouched"; then
  adopt
  stage src/app.ts
  run_hook Bash 'git commit -m "Add app"'
  INSTALLED="$(find .git/hooks -type f ! -name '*.sample' 2>/dev/null)"
  if [ -n "$INSTALLED" ]; then fail "unexpected git hooks: $INSTALLED"; fi
  if ! git commit -q -m "Human commit"; then fail "a plain human git commit should succeed"; fi
  case_end
fi

# --- summary -----------------------------------------------------------------

echo
echo "$PASSED passed, $FAILED failed, $SKIPPED skipped"
if [ $((PASSED + FAILED)) -eq 0 ]; then
  echo "no case name contains \"$FILTER\""
  exit 1
fi
[ "$FAILED" -eq 0 ]
