#!/usr/bin/env bash
# Covers: hooks/ lib/req-check.sh lib/trace-check.sh lib/test-patterns.gitignore
# Tests for the drift check hook (hooks/drift-check.sh).
#
# Each case builds a throwaway git repo, pipes the PreToolUse JSON Claude Code
# sends for a tool_input.command into the hook with that repo as the working
# directory, and asserts allow or deny plus the deny message.
#
# Runs under Git Bash (or any bash) with only bash, perl, git and coreutils.
# Cases run in parallel shards (-j N, default: the number of cores). Pass text
# to run only the cases whose names contain any of it:
#   bash tests/drift-check.test.sh
#   bash tests/drift-check.test.sh drift-ignore
#   bash tests/drift-check.test.sh amend: message: -j 4
# The cases tagged "smoke:" are one per outcome; the pre-commit hook runs them.
#
# Each case is `if case_start "<name>"; then … case_end; fi`, so a case the
# filter skips costs nothing.
#
# On Windows the throwaway repos sit on a case-insensitive filesystem: a path
# that differs only in case from an existing directory (Docs/ beside docs/)
# folds into it, so case-sensitivity cases must use paths that don't collide.

set -u

FILTERS=()
JOBS="$(nproc 2>/dev/null || echo 1)"
while [ $# -gt 0 ]; do
  case "$1" in
    -j) JOBS="$2"; shift 2 ;;
    *) FILTERS+=("$1"); shift ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$ROOT/hooks/drift-check.sh"
HOOKS_JSON="$ROOT/hooks/hooks.json"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# The parent starts one copy of this script per shard, each running every
# JOBS-th case, then prints their output and adds up their counts.
if [ -z "${DRIFT_TEST_SHARD:-}" ] && [ "$JOBS" -gt 1 ]; then
  for ((shard = 0; shard < JOBS; shard++)); do
    DRIFT_TEST_SHARD="$shard/$JOBS" bash "${BASH_SOURCE[0]}" "${FILTERS[@]+"${FILTERS[@]}"}" \
      > "$WORK/shard-$shard.out" 2>&1 &
  done
  wait
  passed=0 failed=0 skipped=0
  for ((shard = 0; shard < JOBS; shard++)); do
    grep -v -E '^[0-9]+ passed, [0-9]+ failed, [0-9]+ skipped$' "$WORK/shard-$shard.out"
    if read -r p f s < <(sed -n -E 's/^([0-9]+) passed, ([0-9]+) failed, ([0-9]+) skipped$/\1 \2 \3/p' "$WORK/shard-$shard.out"); then
      passed=$((passed + p)) failed=$((failed + f)) skipped=$s
    else
      echo "FAIL - shard $shard did not finish"
      failed=$((failed + 1))
    fi
  done
  echo
  echo "$passed passed, $failed failed, $skipped skipped"
  if [ $((passed + failed)) -eq 0 ]; then
    echo "no case name contains any of: ${FILTERS[*]-}"
    exit 1
  fi
  [ "$failed" -eq 0 ]
  exit
fi
SHARD="${DRIFT_TEST_SHARD:-0/1}"

PASSED=0
FAILED=0
SKIPPED=0
SEEN=0
CURRENT=""
CASE_FAILED=0

# --- harness -----------------------------------------------------------------

# One repo with one commit, copied for every case.
SEED="$WORK/seed"
mkdir -p "$SEED"
(
  cd "$SEED" || exit 1
  git init -q
  git config user.email test@example.com
  git config user.name Test
  git config commit.gpgsign false
  git config core.autocrlf false
  echo seed > seed.txt
  git add seed.txt
  git commit -q -m seed
) || exit 1

# Start a case: a copy of the seed repo, as the current directory. Returns 1,
# doing nothing, when the name contains none of FILTERS or the case belongs to
# another shard.
case_start() {
  local filter matches=0
  for filter in "${FILTERS[@]+"${FILTERS[@]}"}"; do
    if [[ "$1" == *"$filter"* ]]; then matches=1; fi
  done
  if [ "${#FILTERS[@]}" -gt 0 ] && [ "$matches" -eq 0 ]; then
    SKIPPED=$((SKIPPED + 1))
    return 1
  fi
  SEEN=$((SEEN + 1))
  if [ $((SEEN % ${SHARD#*/})) -ne "${SHARD%/*}" ]; then return 1; fi
  CURRENT="$1"
  CASE_FAILED=0
  REPO="$WORK/repo-$((PASSED + FAILED))"
  cp -r "$SEED" "$REPO"
  cd "$REPO" || exit 1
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
  echo "Drift check: this commit changes source files ($1) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged — <reason>\"; if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
}
DENY_UNSEEABLE='Drift check can'\''t see what this commit will include. Stage files with git add in a separate command, then run git commit -m "…" with no paths and no -a.'
DENY_NO_MESSAGE='Drift check needs the commit message up front. Pass it with -m or -F (or -C / --no-edit).'
DENY_TRAILER='The Requirements trailer must be in the message'\''s final trailer block and give a reason of at least three words: "Requirements: unchanged — <reason>".'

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

  if case_start "smoke: $TOOL: a source file without an area file is denied with message 1"; then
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

  if case_start "smoke: $TOOL: the same commit passes when its message ends with the trailer"; then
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

  # --- commits the hook can't fully see ---

  for COMMAND in 'git add src/app.ts && git commit -m "Add app"' 'git add . ; git commit -m "Add app"' \
    'git commit -a -m "Add app"' 'git commit -am "Add app"' 'git commit --all -m "Add app"' \
    'git commit -m "Add app" src/app.ts' 'git commit -m "Add app" -- src/app.ts' \
    'git commit --pathspec-from-file=paths.txt -m "Add app"'; do
    if case_start "$TOOL: unseeable: \`$COMMAND\` is denied with message 2"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_UNSEEABLE"
      case_end
    fi
  done

  if [ "$TOOL" = Bash ]; then
    WRAPPED=('if true; then git commit -m "Add app"; fi' '{ git commit -m "Add app"; }' '(git commit -m "Add app")')
    STAGE_THEN_COMMIT='git add src/app.ts && if true; then git commit -m "Add app"; fi'
  else
    WRAPPED=('if ($?) { git commit -m "Add app" }' 'if (Test-Path x) { echo hi } else { git commit -m "Add app" }' '& git commit -m "Add app"')
    STAGE_THEN_COMMIT='git add src/app.ts; if ($?) { git commit -m "Add app" }'
  fi
  for COMMAND in "${WRAPPED[@]}"; do
    if case_start "$TOOL: wrapped: a commit inside \`$COMMAND\` is still checked"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi
  done

  for COMMAND in "$STAGE_THEN_COMMIT" \
    'git stash push -- docs/requirements/auth.md; git commit -m "Add app"' \
    'GIT_INDEX_FILE=other.index git commit -m "Add app"' \
    'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour"; git commit -m "Add app"' \
    'git commit --amen --no-edit' 'git commit --pathspec-from=paths.txt -m "Add app"' 'git commit -p -m "Add app"'; do
    if case_start "$TOOL: unseeable: \`$COMMAND\` is denied with message 2"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_UNSEEABLE"
      case_end
    fi
  done

  if case_start "smoke: $TOOL: unseeable: \`git commit -am\` is denied with message 2"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -am "Add app"'
    assert_deny "$DENY_UNSEEABLE"
    case_end
  fi

  if case_start "smoke: $TOOL: message: \`git commit\` alone is denied with message 3"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit'
    assert_deny "$DENY_NO_MESSAGE"
    case_end
  fi

  if case_start "$TOOL: unseeable: option values aren't taken for paths"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit --author "A U Thor <a@example.com>" --date now --cleanup strip -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour"'
    assert_allow
    case_end
  fi

  # --- where the message comes from ---

  for COMMAND in 'git commit' 'git commit -v' 'git commit -c HEAD'; do
    if case_start "$TOOL: message: \`$COMMAND\` is denied with message 3"; then
      adopt
      stage tests/a.py
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_NO_MESSAGE"
      case_end
    fi
  done

  if case_start "$TOOL: message: -F reads the message from that file"; then
    adopt
    stage src/app.ts
    printf 'Rename helper\n\nRequirements: unchanged — pure rename, no behaviour\n' > msg.txt
    run_hook "$TOOL" 'git commit -F msg.txt'
    assert_allow
    printf 'Rename helper\n' > msg.txt
    run_hook "$TOOL" 'git commit --file=msg.txt'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: message: -F with CRLF line endings reads the same"; then
    adopt
    stage src/app.ts
    printf 'Rename helper\r\n\r\nRequirements: unchanged — pure rename, no behaviour\r\n' > msg.txt
    run_hook "$TOOL" 'git commit -F msg.txt'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: message: -F - (stdin) is denied with message 3"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -F -'
    assert_deny "$DENY_NO_MESSAGE"
    case_end
  fi

  if case_start "$TOOL: message: -C reads that commit's message"; then
    adopt
    git commit -q --allow-empty -m 'Earlier' -m 'Requirements: unchanged — pure rename, no behaviour'
    git commit -q --allow-empty -m 'Latest'
    stage src/app.ts
    run_hook "$TOOL" 'git commit -C HEAD~1'
    assert_allow
    run_hook "$TOOL" 'git commit -C HEAD'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: message: --no-edit counts as having the message"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit --no-edit'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: message: --trailer adds to the message"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" --trailer "Requirements: unchanged — pure rename, no behaviour"'
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: message: the tool's own multi-line form is read"; then
    adopt
    stage src/app.ts
    if [ "$TOOL" = Bash ]; then
      run_hook "$TOOL" 'git commit -m "$(cat <<'\''EOF'\''
Rename helper

Says "why" with quotes and $dollars.

Requirements: unchanged — pure rename, no behaviour
Co-Authored-By: Someone <someone@example.com>
EOF
)"'
    else
      run_hook "$TOOL" "git commit -m @'
Rename helper

Says \"why\" with quotes and \$dollars.

Requirements: unchanged — pure rename, no behaviour
Co-Authored-By: Someone <someone@example.com>
'@"
    fi
    assert_allow
    case_end
  fi

  if case_start "$TOOL: message: the multi-line form with the trailer outside the final block is denied"; then
    adopt
    stage src/app.ts
    if [ "$TOOL" = Bash ]; then
      run_hook "$TOOL" 'git commit -m "$(cat <<'\''EOF'\''
Add app

Requirements: unchanged — pure rename, no behaviour

Co-Authored-By: Someone <someone@example.com>
EOF
)" && git log -1'
    else
      run_hook "$TOOL" "git commit -m @'
Add app

Requirements: unchanged — pure rename, no behaviour

Co-Authored-By: Someone <someone@example.com>
'@; git log -1"
    fi
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: message: a variable the shell would expand is denied with message 3"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — $a $b $c"'
    assert_deny "$DENY_NO_MESSAGE"
    case_end
  fi

  if case_start "$TOOL: message: a -C value can't smuggle in an option"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -C --output=written.txt'
    if [ "$HOOK_STATUS" -eq 0 ]; then fail "expected the hook to fail on a bad -C value"; fi
    if [ -e written.txt ]; then fail "the -C value ran as an option"; fi
    case_end
  fi

  if case_start "$TOOL: message: --trailer joins an existing final trailer block"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour" --trailer "Co-Authored-By: Someone <s@example.com>"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: message: a 'Requirements:' line that isn't the trailer gets message 1"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Fix" -m "Requirements: none of the above apply here"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if [ "$TOOL" = Bash ]; then
    if case_start "$TOOL: message: an unquoted heredoc with nothing to expand is read"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" 'git commit -m "$(cat <<EOF
Rename helper

Says "why".

Requirements: unchanged — pure rename, no behaviour
EOF
)"'
      assert_allow
      run_hook "$TOOL" 'git commit -m "$(cat <<EOF
Rename helper in $dir

Requirements: unchanged — pure rename, no behaviour
EOF
)"'
      assert_deny "$DENY_NO_MESSAGE"
      case_end
    fi

    if case_start "$TOOL: message: a heredoc with CRLF line endings is read"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" $'git commit -m "$(cat <<\'EOF\'\r\nRename helper\r\n\r\nRequirements: unchanged \xe2\x80\x94 pure rename, no behaviour\r\nEOF\r\n)"'
      assert_allow
      case_end
    fi
  else
    if case_start "$TOOL: message: PowerShell quoting: '' and backtick escapes"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" "git commit -m 'Rename helper' -m 'Requirements: unchanged — it''s a pure rename'"
      assert_allow
      run_hook "$TOOL" 'git commit -m "Rename helper`n`nRequirements: unchanged — pure rename, no behaviour"'
      assert_allow
      case_end
    fi
  fi

  # --- amend ---

  if case_start "$TOOL: amend: checks HEAD~1..index, not just what's newly staged"; then
    adopt
    stage src/app.ts
    git commit -q -m 'Add app'
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: amend: without a new message, HEAD's message is used"; then
    adopt
    stage src/app.ts
    git commit -q -m 'Rename helper' -m 'Requirements: unchanged — pure rename, no behaviour'
    stage src/util.ts
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_allow
    run_hook "$TOOL" 'git commit --amend'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: amend: a new message replaces HEAD's"; then
    adopt
    stage src/app.ts
    git commit -q -m 'Rename helper' -m 'Requirements: unchanged — pure rename, no behaviour'
    run_hook "$TOOL" 'git commit --amend -m "Rename helper"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: amend: an area file in HEAD counts"; then
    adopt
    stage src/app.ts docs/requirements/auth.md
    git commit -q -m 'Add login'
    stage src/util.ts
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: amend: the root commit is checked against the empty tree"; then
    git checkout -q --orphan fresh
    git rm -q -r --cached .
    mkdir -p docs/requirements
    echo '# Requirements' > docs/requirements/README.md
    stage src/app.ts docs/requirements/README.md
    git commit -q -m 'Start'
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  # --- trailer ---

  if case_start "$TOOL: trailer: other trailers after it in the final block still count"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour
Co-Authored-By: Someone <someone@example.com>"'
    assert_allow
    case_end
  fi

  for DASH in '-' '--'; do
    if case_start "$TOOL: trailer: \`$DASH\` is accepted in place of the em dash"; then
      adopt
      stage src/app.ts
      run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"Requirements: unchanged $DASH pure rename, no behaviour\""
      assert_allow
      case_end
    fi
  done

  if case_start "$TOOL: trailer: a mention earlier in the body is denied with message 4"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour" -m "More notes here." -m "Co-Authored-By: Someone <someone@example.com>"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: one in a final paragraph that also holds prose is denied with message 4"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Some closing prose.
Requirements: unchanged — pure rename, no behaviour"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: as the subject line alone it is not a trailer block, message 4"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Requirements: unchanged — pure rename, no behaviour"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "smoke: $TOOL: trailer: a reason under three words is denied with message 4"; then
    adopt
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: an area file makes a bad trailer irrelevant"; then
    adopt
    stage src/app.ts docs/requirements/auth.md
    run_hook "$TOOL" 'git commit -m "Add login" -m "Requirements: unchanged — no"'
    assert_allow
    case_end
  fi

  # restored: a fix that brings code back in line with an unchanged requirement.
  restored_repo() {
    adopt
    printf '# Auth\n\n## Requirements\n\n### req-aut-004: Lock after failures\n\n### ~~req-aut-002~~: Old (retired)\n' > docs/requirements/auth.md
    git add docs/requirements/auth.md
    git commit -q -m 'Add auth area'
    stage src/app.ts
  }

  if case_start "smoke: $TOOL: restored: a trailer naming an active requirement passes"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: restored: a trailer naming an unknown requirement is denied"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-009"'
    assert_deny 'The restored trailer names req-aut-009, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a trailer naming a retired requirement is denied"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-002"'
    assert_deny 'The restored trailer names req-aut-002, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: an ID that appears only as an example in README.md is denied"; then
    restored_repo
    printf '### req-aut-003: Example\n' >> docs/requirements/README.md
    git add docs/requirements/README.md
    git commit -q -m 'Example'
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-003"'
    assert_deny 'The restored trailer names req-aut-003, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a trailer with no ID is denied"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — the lock requirement"'
    assert_deny 'The restored trailer must be in the message'\''s final trailer block and name a Requirement ID: "Requirements: restored — req-xxx-nnn".'
    case_end
  fi

  if case_start "$TOOL: restored: a trailer outside the final block is denied"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004" -m "Some closing prose."'
    assert_deny 'The restored trailer must be in the message'\''s final trailer block and name a Requirement ID: "Requirements: restored — req-xxx-nnn".'
    case_end
  fi

  if case_start "$TOOL: restored: a hyphen or double hyphen stands in for the em dash"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored - req-aut-004"'
    assert_allow
    git reset -q --soft HEAD
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored -- req-aut-004"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: restored: several IDs must each be active"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004
Requirements: restored — req-aut-004"'
    assert_allow
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004
Requirements: restored — req-aut-009"'
    assert_deny 'The restored trailer names req-aut-009, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a bad unchanged trailer beside a restored one is still denied"; then
    restored_repo
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: unchanged — no
Requirements: restored — req-aut-004"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: restored: amend reads active requirements from HEAD"; then
    restored_repo
    git commit -q -m 'Fix' -m 'Requirements: restored — req-aut-004'
    stage src/app.ts
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: a hook crash exits non-zero instead of allowing"; then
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

if case_start "exempt tests: a *.spec.* file in a nested directory passes without a trailer"; then
  adopt
  stage packages/web/src/components/button/button.spec.tsx
  run_hook Bash 'git commit -m "Tidy"'
  assert_allow
  case_end
fi

# The test-file patterns come from lib/test-patterns.gitignore. A copy of the
# hook whose lib/ lacks a readable one must deny a source commit, not allow it.
for BROKEN in missing unreadable; do
  if case_start "test patterns $BROKEN: a commit staging a test file is denied"; then
    PLUGIN="$WORK/plugin-$BROKEN"
    mkdir -p "$PLUGIN/hooks" "$PLUGIN/lib"
    cp "$HOOK" "$PLUGIN/hooks/"
    # A directory in the file's place: it exists, but cat can't read it.
    [ "$BROKEN" = unreadable ] && mkdir "$PLUGIN/lib/test-patterns.gitignore"
    adopt
    stage tests/a.py
    HOOK="$PLUGIN/hooks/drift-check.sh" run_hook Bash 'git commit -m "Tidy"'
    assert_deny "Drift check can't read its test-file patterns (lib/test-patterns.gitignore in the plugin). Reinstall the plugin."
    case_end
  fi
done

# shall: a requirement the commit adds, or whose Statement it changes, has at
# most one "shall".
deny_shall() {
  echo "Drift check: a requirement this commit adds or rewrites has more than one \"shall\" ($1). Split it into requirements with one \"shall\" each; error or rejection behaviour is its own requirement."
}

# area <path> <requirement>...: write an area file holding the requirements
# given, each `<id>|<title>|<statement>|<status>`.
area() {
  local path="$1" req id title statement status; shift
  mkdir -p "$(dirname "$path")"
  {
    printf '# Area\n\nThe system shall do what this area says.\n\n## Requirements\n'
    for req in "$@"; do
      IFS='|' read -r id title statement status <<< "$req"
      printf '\n### %s: %s\n\n%s\n\n- Status: %s\n- Rationale: Users asked.\n' "$id" "$title" "$statement" "$status"
    done
  } > "$path"
}
ONE='req-aut-001|Lock|When a user fails sign-in 5 times, the system shall lock the account.|approved'
TWO='req-aut-002|Parser|The parser shall not mutate its inputs and shall have no side effects other than logging.|approved'
TWO_RESTATED='req-aut-001|Lock|When a user fails sign-in 5 times, the system shall lock the account and shall email the user.|approved'

# Commit the area files given, as they stand, at HEAD.
commit_areas() {
  git add "$@"
  git commit -q -m 'Add areas'
}

if case_start "smoke: shall: a new requirement with two \"shall\"s is denied, naming the file and ID"; then
  adopt
  area docs/requirements/auth.md "$ONE"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$ONE" "$TWO"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Add parser requirement"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: rewriting a one-\"shall\" Statement to have two is denied"; then
  adopt
  area docs/requirements/auth.md "$ONE"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$TWO_RESTATED"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Email on lock"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-001: 2 "shall"s')"
  case_end
fi

if case_start "shall: editing only an attribute of a requirement whose Statement at HEAD has two passes"; then
  adopt
  area docs/requirements/auth.md "$ONE" "$TWO"
  commit_areas docs/requirements/auth.md
  if ! git show HEAD:docs/requirements/auth.md | grep -q 'shall not mutate its inputs and shall have'; then
    fail "HEAD should hold the two-\"shall\" Statement"
  fi
  area docs/requirements/auth.md "$ONE" "${TWO%approved}proposed"
  git add docs/requirements/auth.md
  if git diff --cached --quiet; then fail "the attribute edit should be staged"; fi
  run_hook Bash 'git commit -m "Parser done"'
  assert_allow
  case_end
fi

if case_start "shall: moving a two-\"shall\" requirement unchanged to another area file passes"; then
  adopt
  area docs/requirements/auth.md "$ONE" "$TWO"
  commit_areas docs/requirements/auth.md
  if ! git show HEAD:docs/requirements/auth.md | grep -q 'shall not mutate its inputs and shall have'; then
    fail "HEAD should hold the two-\"shall\" Statement in auth.md"
  fi
  area docs/requirements/auth.md "$ONE"
  area docs/requirements/parse.md "$TWO"
  git add docs/requirements/auth.md docs/requirements/parse.md
  run_hook Bash 'git commit -m "Move parser requirement"'
  assert_allow
  case_end
fi

if case_start "shall: the count reads the staged blob, not a fix left unstaged"; then
  adopt
  area docs/requirements/auth.md "$ONE"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$ONE" "$TWO"
  git add docs/requirements/auth.md
  area docs/requirements/auth.md "$ONE"
  if git diff --quiet; then fail "the working tree should hold the unstaged fix"; fi
  run_hook Bash 'git commit -m "Add parser requirement"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: an amend compares with HEAD's parent, so it can't keep a two-\"shall\" requirement HEAD added"; then
  adopt
  area docs/requirements/auth.md "$ONE" "$TWO"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$ONE" "${TWO%approved}implemented"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit --amend -m "Add areas"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: a staged heading req-check can't parse is denied, naming the file"; then
  adopt
  area docs/requirements/auth.md "$ONE"
  printf '\n### req-aut-003 No colon\n\nThe system shall work.\n\n- Status: approved\n' >> docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Add requirement"'
  assert_deny "Drift check can't count \"shall\"s in the staged area files (req-check: docs/requirements/auth.md:14: cannot parse requirement heading: ### req-aut-003 No colon). Fix the file and stage it again."
  case_end
fi

if case_start "shall: deleting an area file with two-\"shall\" requirements passes"; then
  adopt
  area docs/requirements/auth.md "$ONE" "$TWO"
  area docs/requirements/parse.md "$ONE"
  commit_areas docs/requirements/auth.md docs/requirements/parse.md
  git rm -q docs/requirements/auth.md
  if ! git diff --cached --name-only | grep -q auth.md; then fail "the delete should be staged"; fi
  run_hook Bash 'git commit -m "Drop auth area"'
  assert_allow
  case_end
fi

if case_start "shall: with no docs/requirements/README.md a two-\"shall\" requirement passes"; then
  area docs/requirements/auth.md "$TWO"
  git add docs/requirements/auth.md
  if git diff --cached --quiet; then fail "the two-\"shall\" requirement should be staged"; fi
  run_hook Bash 'git commit -m "Add parser requirement"'
  assert_allow
  case_end
fi

if case_start "shall: rewriting a two-\"shall\" Statement to a different two-\"shall\" one is denied"; then
  adopt
  area docs/requirements/auth.md "$TWO"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "${TWO/logging/tracing}"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Reword parser requirement"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: the deny message names every finding, in each file"; then
  adopt
  area docs/requirements/auth.md "$TWO" "$TWO_RESTATED"
  area docs/requirements/parse.md "${TWO/req-aut-002/req-aut-003}"
  git add docs/requirements/auth.md docs/requirements/parse.md
  run_hook Bash 'git commit -m "Add requirements"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s; docs/requirements/auth.md: req-aut-001: 2 "shall"s; docs/requirements/parse.md: req-aut-003: 2 "shall"s')"
  case_end
fi

if case_start "shall: a NUL byte can't cut a rewritten Statement short to match HEAD's"; then
  adopt
  area docs/requirements/auth.md 'req-aut-002|Parser|The parser shall do X.|approved'
  commit_areas docs/requirements/auth.md
  printf '# Area\n\n## Requirements\n\n### req-aut-002: Parser\n\nThe parser shall do X.\0 It shall also do Y.\n\n- Status: approved\n' > docs/requirements/auth.md
  git add docs/requirements/auth.md
  if [ "$(git cat-file blob :docs/requirements/auth.md | tr -cd '\0' | wc -c)" -eq 0 ]; then fail "the staged file should hold a NUL byte"; fi
  run_hook Bash 'git commit -m "Reword parser requirement"'
  assert_deny "Drift check can't count \"shall\"s in the staged area files (req-check: docs/requirements/auth.md:7: contains a NUL byte). Fix the file and stage it again."
  case_end
fi

# trace: a commit staging an area file or a test file may not add a broken
# trace (lib/trace-check.sh), comparing the index with the base.
deny_trace() {
  echo "Drift check: this commit breaks a trace between docs/requirements/ and the tests ($1). Fix each one in this same commit: point the Verification at the test's current path and name, cite a live Requirement ID, or give an implemented requirement a test. No trailer overrides this."
}

# Commit a repo whose traces all resolve: an Areas table with aut (auth.md),
# req-aut-001 implemented and tested by tests/auth.test.sh, req-aut-002
# retired.
trace_repo() {
  mkdir -p docs/requirements tests
  printf '# Requirements\n\n## Areas\n\n| Code | Area | File | Scope |\n|---|---|---|---|\n| aut | Authentication | auth.md | Sign-in. |\n' > docs/requirements/README.md
  printf '# Area\n\nScope.\n\n## Requirements\n\n### req-aut-001: Lock\n\nThe system shall lock the account.\n\n- Status: implemented\n- Rationale: Users asked.\n- Verification: test: tests/auth.test.sh "req-aut-001 locks after 5 failures"\n\n### ~~req-aut-002~~: Old (retired)\n\nThe system shall not.\n\n- Status: retired\n- Rationale: Replaced.\n' > docs/requirements/auth.md
  printf 'test "req-aut-001 locks after 5 failures"\n' > tests/auth.test.sh
  git add docs/requirements tests
  git commit -q -m 'Add traced requirement'
}

# write_and_stage <path> <content>: write a file and stage it.
write_and_stage() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" > "$1"
  git add -- "$1"
}

if case_start "trace: renaming a test named in an untouched area file's Verification is denied, naming the area file and ID"; then
  adopt
  trace_repo
  git mv tests/auth.test.sh tests/login.test.sh
  git diff --cached --quiet -- docs/requirements || fail "the area file should be untouched"
  run_hook Bash 'git commit -m "Rename auth test"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file')"
  case_end
fi

if case_start "trace: deleting a test file named in a Verification is denied"; then
  adopt
  trace_repo
  git rm -q tests/auth.test.sh
  if ! git diff --cached --name-only | grep -q tests/auth.test.sh; then fail "the delete should be staged"; fi
  run_hook Bash 'git commit -m "Drop auth test"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file')"
  case_end
fi

if case_start "smoke: trace: a staged test citing a mistyped Requirement ID is denied"; then
  adopt
  trace_repo
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks after an hour"'
  run_hook Bash 'git commit -m "Add unlock test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: a staged test citing a retired requirement is denied"; then
  adopt
  trace_repo
  write_and_stage tests/lock.test.sh 'test "req-aut-002 still holds"'
  run_hook Bash 'git commit -m "Add old test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-002: retired')"
  case_end
fi

if case_start "trace: marking a requirement implemented with test: TBD is denied"; then
  adopt
  trace_repo
  printf '\n### req-aut-003: Unlock\n\nThe system shall unlock the account after an hour.\n\n- Status: implemented\n- Rationale: Users asked.\n- Verification: test: TBD\n' >> docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Unlock done"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-003: implemented with test: TBD')"
  case_end
fi

if case_start "trace: with a broken trace at HEAD, a commit adding none passes and one adding a second is denied, naming only the new one"; then
  adopt
  trace_repo
  write_and_stage tests/old.test.sh 'test "req-aut-008 was never written"'
  git commit -q -m 'Add a test with a broken trace'
  if ! git show HEAD:tests/old.test.sh | grep -q req-aut-008 || git grep -q 'req-aut-008' HEAD -- docs/requirements; then
    fail "HEAD should hold a test citing req-aut-008, which no area file defines"
  fi
  write_and_stage tests/lock.test.sh 'test "req-aut-001 locks for an hour"'
  run_hook Bash 'git commit -m "Add lock test"'
  assert_allow
  write_and_stage tests/unlock.test.sh 'test "req-aut-009 unlocks"'
  run_hook Bash 'git commit -m "Add lock tests"'
  assert_deny "$(deny_trace 'tests/unlock.test.sh: req-aut-009: undefined')"
  case_end
fi

if case_start "trace: the check reads the staged blobs, not a fix left unstaged"; then
  adopt
  trace_repo
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  printf 'test "req-aut-001 unlocks"\n' > tests/lock.test.sh
  if git diff --quiet; then fail "the working tree should hold the unstaged fix"; fi
  run_hook Bash 'git commit -m "Add unlock test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: a Requirements: unchanged trailer doesn't let a broken trace through"; then
  adopt
  trace_repo
  stage src/app.ts
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  run_hook Bash 'git commit -m "Refactor" -m "Requirements: unchanged — pure rename, no behaviour"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: an amend compares with HEAD's parent, so it can't keep a broken trace HEAD added"; then
  adopt
  trace_repo
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  git commit -q -m 'Add unlock test'
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks after an hour"'
  run_hook Bash 'git commit --amend -m "Add unlock test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: fixing a broken trace HEAD has passes"; then
  adopt
  trace_repo
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  git commit -q -m 'Add unlock test'
  if ! git show HEAD:tests/lock.test.sh | grep -q req-aut-010 || git grep -q 'req-aut-010' HEAD -- docs/requirements; then
    fail "HEAD should hold a test citing req-aut-010, which no area file defines"
  fi
  write_and_stage tests/lock.test.sh 'test "req-aut-001 unlocks"'
  run_hook Bash 'git commit -m "Cite the right requirement"'
  assert_allow
  case_end
fi

if case_start "trace: a Verification listing several tests: editing its requirement passes, adding a mistyped entry is denied with that entry's finding"; then
  adopt
  trace_repo
  printf 'test "req-aut-001 unlocks after an hour"\n' >> tests/auth.test.sh
  sed -i 's|^- Verification: .*|- Verification: test: tests/auth.test.sh "req-aut-001 locks after 5 failures"; tests/auth.test.sh "req-aut-001 unlocks after an hour"|' docs/requirements/auth.md
  git add docs/requirements tests
  git commit -q -m 'List two tests'
  git show HEAD:docs/requirements/auth.md | grep -q -F '"req-aut-001 locks after 5 failures"; tests/auth.test.sh "req-aut-001 unlocks after an hour"' ||
    fail "HEAD should hold a Verification listing two tests"
  sed -i 's|^- Rationale: Users asked\.|&\n- Source: docs/stories/lock.md|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  git diff --cached --quiet && fail "the Source edit should be staged"
  run_hook Bash 'git commit -m "Add lock source"'
  assert_allow
  sed -i 's|"req-aut-001 unlocks after an hour"$|&; tests/auth.test.sh "req-aut-001 unlokcs"|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Add lock source and test"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: no test "req-aut-001 unlokcs" in tests/auth.test.sh')"
  case_end
fi

if case_start "trace: a commit staging only the requirements README is checked: dropping an Areas row is denied"; then
  adopt
  trace_repo
  grep -v '^| aut ' docs/requirements/README.md > README.tmp && mv README.tmp docs/requirements/README.md
  git add docs/requirements/README.md
  if [ "$(git diff --cached --name-only)" != docs/requirements/README.md ]; then fail "only the README should be staged"; fi
  run_hook Bash 'git commit -m "Drop the auth area"'
  assert_deny "$(deny_trace 'tests/auth.test.sh: req-aut-001: undefined')"
  case_end
fi

if case_start "trace: the deny message names every new finding"; then
  adopt
  trace_repo
  git mv tests/auth.test.sh tests/login.test.sh
  write_and_stage tests/lock.test.sh 'test "req-aut-010 and req-aut-002"'
  run_hook Bash 'git commit -m "Rework tests"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file; tests/lock.test.sh: req-aut-010: undefined; tests/lock.test.sh: req-aut-002: retired')"
  case_end
fi

if case_start "trace: a trace check error on the staged files is denied with its reason"; then
  adopt
  trace_repo
  git rm -q --cached docs/requirements/README.md
  write_and_stage tests/lock.test.sh 'test "req-aut-001 unlocks"'
  if [ ! -f docs/requirements/README.md ]; then fail "the README should stay in the working tree"; fi
  run_hook Bash 'git commit -m "Add unlock test"'
  assert_deny "Drift check can't run the trace check on the staged files (trace-check: no docs/requirements/README.md). Fix the cause and stage it again."
  case_end
fi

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
if [ $((PASSED + FAILED)) -eq 0 ] && [ -z "${DRIFT_TEST_SHARD:-}" ]; then
  echo "no case name contains any of: ${FILTERS[*]-}"
  exit 1
fi
[ "$FAILED" -eq 0 ]
