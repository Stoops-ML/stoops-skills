#!/usr/bin/env bash
# Covers: hooks/drift-check.sh hooks/hooks.json lib/req-check.sh lib/trace-check.sh lib/paths.sh lib/test-patterns.gitignore lib/*.pl
# Tests for the drift check hook (hooks/drift-check.sh).
#
# Each case works in its own throwaway git repo, pipes the PreToolUse JSON
# Claude Code sends for a tool_input.command into the hook with that repo as
# the working directory, and asserts allow or deny plus the deny message.
#
# Runs under Git Bash (or any bash) with only bash, perl, git and coreutils.
# Pass text to run only the cases whose names contain any of it:
#   bash tests/drift-check.test.sh
#   bash tests/drift-check.test.sh drift-ignore
#   bash tests/drift-check.test.sh amend: message: -j 4
#   SERIAL=1 bash tests/drift-check.test.sh amend:
# The cases tagged "smoke:" are one per outcome; the pre-commit hook runs them.
#
# Each case is `if case_start "<name>" [fixture]; then … case_end; fi`, so a
# case the filter skips costs nothing. The fixture is the repo state the case
# starts from, built once per run and copied into the case's own directory:
#   seed      one commit (the default)
#   adopted   seed plus docs/requirements/README.md (adopt)
#   restored  adopted plus an auth area with req-aut-004 active and
#             req-aut-002 retired (restored_repo)
#   traced    adopted plus a traced requirement and its test (trace_repo)
#   owned     adopted plus an Area table with paths: aut owns /src/auth/ and
#             bil owns /src/billing/ (owned_repo)
#   mono      owned plus a conformed Component, app/, whose own table gives web
#             its src/ (mono_repo)
#
# Cases run in parallel: -j N workers (default: the number of CPUs), each
# taking the next case no worker has claimed, so at most N cases run at once.
# Each case's output is buffered and printed in case order once all are done.
# SERIAL=1 (or -j 1) runs the cases one at a time in this process, printing as
# they go: use it to debug a case that hangs or interferes.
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
if [ -n "${SERIAL:-}" ] && [ "$SERIAL" != 0 ]; then JOBS=1; fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$ROOT/hooks/drift-check.sh"
HOOKS_JSON="$ROOT/hooks/hooks.json"

# A worker shares its parent's WORK; the parent owns it and removes it.
if [ -n "${DRIFT_TEST_WORKER:-}" ]; then
  WORK="$DRIFT_TEST_WORK"
  MODE=worker
else
  WORK="$(mktemp -d)"
  trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$WORK"' EXIT
  MODE=parent
fi
FIXTURES="$WORK/fixtures"

PASSED=0
FAILED=0
SKIPPED=0
SEEN=0
CURRENT=""
CASE_FAILED=0

# --- harness -----------------------------------------------------------------

# Start a case: a copy of fixture $2 (default: seed), as the current
# directory. Returns 1, doing nothing, when the name contains none of FILTERS
# or, in a worker, when another worker has already claimed the case.
case_start() {
  local name="$1" fixture="${2:-seed}" filter matches=0
  for filter in "${FILTERS[@]+"${FILTERS[@]}"}"; do
    if [[ "$name" == *"$filter"* ]]; then matches=1; fi
  done
  if [ "${#FILTERS[@]}" -gt 0 ] && [ "$matches" -eq 0 ]; then
    SKIPPED=$((SKIPPED + 1))
    return 1
  fi
  SEEN=$((SEEN + 1))
  if [ "$MODE" = worker ]; then
    # noclobber makes the redirection an exclusive create: one worker wins.
    set -C
    if ! { printf '%s\n' "$name" > "$WORK/case-$SEEN.claim"; } 2>/dev/null; then
      set +C
      return 1
    fi
    set +C
    exec 3>&1 4>&2 > "$WORK/case-$SEEN.out" 2>&1
  fi
  CURRENT="$name"
  CASE_FAILED=0
  CASE_START=$SECONDS
  REPO="$WORK/repo-$SEEN"
  cp -r "$FIXTURES/$fixture" "$REPO"
  cd "$REPO" || exit 1
}

case_end() {
  cd "$WORK" || exit 1
  printf '%d %s\n' "$((SECONDS - CASE_START))" "$CURRENT" > "$WORK/case-$SEEN.took"
  if [ "$CASE_FAILED" -eq 0 ]; then
    PASSED=$((PASSED + 1))
    echo "ok   - $CURRENT"
  else
    FAILED=$((FAILED + 1))
    echo "FAIL - $CURRENT"
  fi
  if [ "$MODE" = worker ]; then exec 1>&3 2>&4 3>&- 4>&-; fi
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

# A README whose Area table gives aut the file auth.md.
auth_table() {
  printf '# Requirements\n\n## Areas\n\n| Code | Area | File | Scope |\n|---|---|---|---|\n| aut | Authentication | auth.md | Sign-in. |\n'
}

# restored: a fix that brings code back in line with an unchanged requirement.
# Commit an auth area with req-aut-004 active and req-aut-002 retired, and the
# Area table row that gives aut that file (no paths, so it owns no source).
restored_repo() {
  auth_table > docs/requirements/README.md
  printf '# Auth\n\n## Requirements\n\n### req-aut-004: Lock after failures\n\n### ~~req-aut-002~~: Old (retired)\n' > docs/requirements/auth.md
  git add docs/requirements
  git commit -q -m 'Add auth area'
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

# The README's Area table, with a paths column, from "<code> <file> <paths>"
# arguments.
area_table() {
  local code file paths
  printf '# Requirements\n\n## Areas\n\n| Code | Area | File | Scope | Paths |\n|---|---|---|---|---|\n'
  while [ $# -gt 0 ]; do
    read -r code file paths <<< "$1"
    printf '| %s | Area %s | %s | Scope. | %s |\n' "$code" "$code" "$file" "$paths"
    shift
  done
}

AUT='aut auth.md /src/auth/'
BIL='bil billing.md /src/billing/'

# Commit two owned Areas, each with its area file (req-aut-004 and
# req-bil-001) and one source file.
owned_repo() {
  area_table "$AUT" "$BIL" > docs/requirements/README.md
  printf '# Auth\n\n## Requirements\n\n### req-aut-004: Lock\n' > docs/requirements/auth.md
  printf '# Billing\n\n## Requirements\n\n### req-bil-001: Charge\n' > docs/requirements/billing.md
  mkdir -p src/auth src/billing
  echo lock > src/auth/lock.ts
  echo charge > src/billing/charge.ts
  git add docs/requirements src
  git commit -q -m 'Add owned areas'
}

# component <dir> <code>: stage a conformed Component whose table gives the Area
# <code> the Component's src/, with its area file (req-<code>-001) and one
# source file, src/<code>.ts.
component() {
  local dir="$1" code="$2"
  mkdir -p "$dir/docs/requirements" "$dir/src"
  area_table "$code $code.md /src/" > "$dir/docs/requirements/README.md"
  printf '# %s\n\n## Requirements\n\n### req-%s-001: Show\n' "$code" "$code" > "$dir/docs/requirements/$code.md"
  echo "$code" > "$dir/src/$code.ts"
  git add "$dir"
}

# Commit a Component beside the two root Areas.
mono_repo() {
  component app web
  git commit -q -m 'Add the app Component'
}

# Build every fixture once: seed, then each one from the one it extends.
build_fixtures() {
  mkdir -p "$FIXTURES/seed"
  (
    cd "$FIXTURES/seed" || exit 1
    git init -q
    git config user.email test@example.com
    git config user.name Test
    git config commit.gpgsign false
    git config core.autocrlf false
    # Fewer files to copy per case; no case runs a sample hook.
    rm -f .git/hooks/*.sample
    echo seed > seed.txt
    git add seed.txt
    git commit -q -m seed
  ) || return 1
  cp -r "$FIXTURES/seed" "$FIXTURES/adopted"
  (cd "$FIXTURES/adopted" && adopt) || return 1
  cp -r "$FIXTURES/adopted" "$FIXTURES/restored"
  cp -r "$FIXTURES/adopted" "$FIXTURES/traced"
  cp -r "$FIXTURES/adopted" "$FIXTURES/owned"
  (cd "$FIXTURES/restored" && restored_repo) &
  (cd "$FIXTURES/traced" && trace_repo) &
  (cd "$FIXTURES/owned" && owned_repo) &
  wait %1 && wait %2 && wait %3 || return 1
  cp -r "$FIXTURES/owned" "$FIXTURES/mono"
  (cd "$FIXTURES/mono" && mono_repo)
}

# print_file <path>: print a file and set LAST_LINE to its last line. Builtin
# reads only: a cat per case is a process start per case.
print_file() {
  local line
  LAST_LINE=""
  [ -f "$1" ] || return 0
  while IFS= read -r line; do printf '%s\n' "$line"; LAST_LINE="$line"; done < "$1"
}

# print_slowest: the five cases that took longest, in whole seconds. A case
# much slower than the rest holds a worker while the others run out of work.
print_slowest() {
  local took name
  echo
  echo "Slowest cases:"
  cat "$WORK"/case-*.took | sort -rn | head -n 5 | while read -r took name; do
    printf '%5ds  %s\n' "$took" "$name"
  done
}

# print_summary <passed> <failed> <skipped>: the closing lines and the status.
print_summary() {
  [ $(($1 + $2)) -eq 0 ] || print_slowest
  echo
  echo "$1 passed, $2 failed, $3 skipped"
  if [ $(($1 + $2)) -eq 0 ]; then
    echo "no case name contains any of: ${FILTERS[*]-}"
    return 1
  fi
  [ "$2" -eq 0 ]
}

# The parent runs the cases through JOBS workers, each a copy of this script
# that claims cases one at a time, then prints every case's output in case
# order and adds up the results.
run_workers() {
  local w k total="" skipped=0 passed=0 failed=0 seen s name
  for ((w = 0; w < JOBS; w++)); do
    DRIFT_TEST_WORKER="$w" DRIFT_TEST_WORK="$WORK" \
      bash "${BASH_SOURCE[0]}" "${FILTERS[@]+"${FILTERS[@]}"}" > "$WORK/worker-$w.log" 2>&1 &
  done
  wait
  for ((w = 0; w < JOBS; w++)); do
    if [ -f "$WORK/worker-$w.count" ] && read -r seen s < "$WORK/worker-$w.count"; then
      total="$seen" skipped="$s"
    fi
  done
  if [ -z "$total" ]; then
    echo "FAIL - no worker finished"
    for ((w = 0; w < JOBS; w++)); do print_file "$WORK/worker-$w.log"; done
    return 1
  fi
  for ((k = 1; k <= total; k++)); do
    print_file "$WORK/case-$k.out"
    case "$LAST_LINE" in
      "ok   - "*) passed=$((passed + 1)) ;;
      "FAIL - "*) failed=$((failed + 1)) ;;
      *)
        name="case $k"
        if [ -f "$WORK/case-$k.claim" ]; then read -r name < "$WORK/case-$k.claim"; fi
        echo "FAIL - $name (did not finish)"
        failed=$((failed + 1))
        ;;
    esac
  done
  # Anything a worker printed outside a case, such as a crash before one.
  for ((w = 0; w < JOBS; w++)); do print_file "$WORK/worker-$w.log"; done
  print_summary "$passed" "$failed" "$skipped"
}

if [ "$MODE" = parent ]; then
  build_fixtures || { echo "FAIL - could not build the fixtures"; exit 1; }
  if [ "$JOBS" -gt 1 ]; then
    run_workers
    exit
  fi
fi

# Write a file and stage it.
stage() {
  local path
  for path in "$@"; do
    mkdir -p "$(dirname "$path")"
    echo "change $RANDOM" >> "$path"
    git add "$path"
  done
}

# Write a file and stage it.
write_and_stage() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" > "$1"
  git add -- "$1"
}

TRAILER='Requirements: unchanged — pure rename, no behaviour'

# Commit what's staged under the trailer.
commit_side() {
  git commit -q -m "$1" -m "$TRAILER"
}

# Branch "feature" off here; MAIN keeps the branch to come back to.
branch_feature() {
  MAIN="$(git symbolic-ref --short HEAD)"
  git checkout -q -b feature
}

# Commit what's staged on "feature", go back and commit a change to
# src/main.ts, so the two have diverged.
leave_feature() {
  commit_side 'Change on feature'
  git checkout -q "$MAIN"
  write_and_stage src/main.ts main
  commit_side 'Change on main'
}

# Merge the branches given (default: feature) and stop before the commit,
# whether or not there are conflicts.
start_merge() {
  git merge -q --no-commit "${@:-feature}" >/dev/null 2>&1
  if ! git rev-parse -q --verify MERGE_HEAD >/dev/null; then fail "a merge should be in progress"; fi
}

# A conflicted merge of "feature": both sides change src/app.ts, and feature
# alone changes src/other.ts. Nothing is resolved yet.
conflicted_merge() {
  write_and_stage src/app.ts base
  write_and_stage src/other.ts base
  commit_side 'Add app'
  branch_feature
  write_and_stage src/app.ts theirs
  write_and_stage src/other.ts theirs
  commit_side 'Change on feature'
  git checkout -q "$MAIN"
  write_and_stage src/app.ts ours
  commit_side 'Change on main'
  start_merge
  if [ -z "$(git ls-files -u -- src/app.ts)" ]; then fail "src/app.ts should conflict"; fi
}

run_hook_with_git() {
  # A `git` ahead of the real one on the hook's PATH: $1 is bash that runs
  # first, with git's arguments, and may answer or fail in git's place. $2 is
  # the commit command.
  local shim="$REPO.shim" path="$PATH"
  mkdir -p "$shim"
  printf '#!/usr/bin/env bash\n%s\nexec "%s" "$@"\n' "$1" "$(command -v git)" > "$shim/git"
  chmod +x "$shim/git"
  PATH="$shim:$PATH"
  run_hook Bash "$2"
  PATH="$path"
}

BS='\'
NATIVE_WORK=""
if command -v cygpath >/dev/null 2>&1; then NATIVE_WORK="$(cygpath -w "$WORK")"; fi

# json_string <text>: sets JSON to <text> as a quoted JSON string. Text outside
# ASCII is passed through as the UTF-8 it is.
json_string() {
  local s="$1" i ch code
  s="${s//"$BS"/"$BS$BS"}"
  s="${s//\"/"$BS"\"}"
  s="${s//$'\n'/"${BS}n"}"
  s="${s//$'\r'/"${BS}r"}"
  s="${s//$'\t'/"${BS}t"}"
  if [[ "$s" == *[$'\001'-$'\037']* ]]; then
    for ((i = 1; i < 32; i++)); do
      printf -v code '%04x' "$i"
      printf -v ch "\\u$code"
      s="${s//"$ch"/"${BS}u$code"}"
    done
  fi
  JSON="\"$s\""
}

# Run the hook as Claude Code would for tool $1 with command $2.
# Sets HOOK_STATUS, HOOK_STDOUT, DECISION (allow|deny) and REASON.
run_hook() {
  local tool="$1" command="$2" input cwd
  # Claude Code sends a native path: C:\Users\... on Windows.
  cwd="$PWD"
  if [ -n "$NATIVE_WORK" ] && [[ "$cwd" == "$WORK"/* ]]; then
    cwd="$NATIVE_WORK${cwd#"$WORK"}"
    cwd="${cwd//\//$BS}"
  elif [ -n "$NATIVE_WORK" ]; then
    cwd="$(cygpath -w "$cwd")"
  fi
  # Encoded in bash: a perl per call to do it slows the smoke cases, which the
  # commit guard waits on.
  json_string "$command"; command="$JSON"
  json_string "$cwd"
  input="{\"cwd\":$JSON,\"hook_event_name\":\"PreToolUse\",\"session_id\":\"test\",\"tool_input\":{\"command\":$command,\"description\":\"test\"},\"tool_name\":\"$tool\"}"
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

# The hook failed, so onFailure: "block" stops the commit.
assert_failed() {
  if [ "$HOOK_STATUS" -eq 0 ]; then fail "expected the hook to exit non-zero, got $DECISION with status 0"; fi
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
    # The messages are long, so show each from just before where they differ.
    local at=0 from
    while [ "${1:at:1}" = "${REASON:at:1}" ]; do at=$((at + 1)); done
    from=$((at > 30 ? at - 30 : 0))
    fail "wrong deny message, differing at character $at"
    fail "  expected: ${1:from:150}"
    fail "  actual:   ${REASON:from:150}"
  fi
}

deny_1() {
  echo "Drift check: this commit changes source files ($1) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged — <reason>\"; if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
}
DENY_UNSEEABLE='Drift check can'\''t see what this commit will include. Stage files with git add in a separate command, then run git commit -m "…" with no paths and no -a.'
DENY_NO_MESSAGE='Drift check needs the commit message up front. Pass it with -m or -F (or -C / --no-edit).'
DENY_TRAILER='The Requirements trailer must be in one of the message'\''s closing paragraphs (trailer lines only, with no prose after them) and give a reason of at least three words: "Requirements: unchanged — <reason>", or "Requirements: unchanged (xxx) — <reason>" for one Area.'
DENY_RESTORED='The restored trailer must be in one of the message'\''s closing paragraphs (trailer lines only, with no prose after them) and name a Requirement ID: "Requirements: restored — req-xxx-nnn".'

# Message 1 as worded for a commit that finishes a merge.
deny_merge() {
  local message
  message="$(deny_1 "$1")"
  echo "${message/this commit changes/this merge\'s resolution changes}"
}

# drift_ignore_in <dir> <line>...: write and stage the Component's drift ignore
# file.
drift_ignore_in() {
  local dir="$1"
  shift
  printf '%s\n' "$@" > "$dir/docs/requirements/.drift-ignore"
  git add "$dir/docs/requirements/.drift-ignore"
}

# Write docs/requirements/.drift-ignore with the lines given, and commit it.
drift_ignore() {
  printf '%s\n' "$@" > docs/requirements/.drift-ignore
  git add docs/requirements/.drift-ignore
  git commit -q -m 'Add .drift-ignore'
}

# Two repos beside the case's own: CONFORMED, which has adopted the workflow,
# and PLAIN, which hasn't, each with a source file staged.
other_repos() {
  CONFORMED="$REPO.conformed"
  PLAIN="$REPO.plain"
  cp -r "$FIXTURES/adopted" "$CONFORMED"
  cp -r "$FIXTURES/seed" "$PLAIN"
  (cd "$CONFORMED" && stage src/other.ts)
  (cd "$PLAIN" && stage src/other.ts)
}

DENY_DIRECTORY='Drift check can'\''t work out which directory this commit goes to. Commit with a literal path, such as git -C /path/to/repo commit -m "…".'

# --- cases -------------------------------------------------------------------

for TOOL in Bash PowerShell; do

  if case_start "$TOOL: no docs/requirements/README.md means everything passes, silently"; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: a source file without an area file is denied with message 1" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: the same commit passes when it also stages an area file" adopted; then
    stage src/app.ts docs/requirements/auth.md
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: the same commit passes when its message ends with the trailer" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: a single-quoted message with the trailer passes" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m 'Rename helper

Requirements: unchanged — pure rename, no behaviour'"
    assert_allow
    case_end
  fi

  if case_start "$TOOL: the README alone is not an area file" adopted; then
    stage src/app.ts docs/requirements/README.md
    run_hook "$TOOL" 'git commit -m "Add app"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: merge: a hand-resolved conflict is denied, naming only the file the resolution wrote" adopted; then
    conflicted_merge
    write_and_stage src/app.ts resolved
    run_hook "$TOOL" 'git commit --no-edit'
    assert_deny "$(deny_merge 'src/app.ts')"
    run_hook "$TOOL" "git commit -m \"Merge branch 'feature'\""
    assert_deny "$(deny_merge 'src/app.ts')"
    run_hook "$TOOL" "git commit -m \"Merge branch 'feature'\" -m \"$TRAILER\""
    assert_allow
    case_end
  fi

  for COMMAND in 'git merge --continue' 'git merge feature' 'git rebase main' 'git cherry-pick abc123' 'git revert HEAD' 'git status' 'ls -la' 'echo git commit'; do
    if case_start "$TOOL: \`$COMMAND\` passes" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_allow
      case_end
    fi
  done

  if case_start "$TOOL: \`git -C <dir> commit\` checks that repo" adopted; then
    stage src/app.ts
    REPO_DIR="$(pwd)"
    cd "$WORK" || exit 1
    run_hook "$TOOL" "git -C '$REPO_DIR' commit -m \"Add app\""
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  # --- the directory a commit goes to ---

  if [ "$TOOL" = Bash ]; then
    FOLLOWED=('cd DIR && git commit -m x' 'cd DIR; git commit -m x' $'cd DIR\ngit commit -m x'
      $'cd DIR &&\ngit commit -m x' 'cd -- DIR && git commit -m x' 'cd -P DIR && git commit -m x'
      'pushd DIR && git commit -m x && popd' 'pushd DIR >/dev/null; git commit -m x'
      'git status && cd DIR && git commit -m x' 'cd DIR || exit 1; git commit -m x'
      '(cd DIR && git commit -m x)' 'cd DIR && { git commit -m x; }'
      'echo $(date -u) && cd DIR && git commit -m x'
      'if true; then echo hi; fi; cd DIR && git commit -m x' 'for f in a; do echo; done; cd DIR && git commit -m x'
      'case x in x) echo ;; esac; cd DIR && git commit -m x'
      'cd DIR || { echo no; exit 1; }; git commit -m x' $'cd DIR || {\n  exit 1\n}\ngit commit -m x')
  else
    FOLLOWED=('cd DIR; git commit -m x' $'Set-Location DIR\ngit commit -m x'
      'Set-Location -Path DIR; git commit -m x' 'set-location -LiteralPath DIR; git commit -m x'
      'sl DIR; git commit -m x' 'Push-Location DIR; git commit -m x; Pop-Location'
      'pushd DIR | Out-Null; git commit -m x' 'Set-Location DIR; if ($?) { git commit -m x }'
      'if (Test-Path x) { echo hi }; Set-Location DIR; git commit -m x' '(Set-Location DIR); git commit -m x'
      'Set-Location DIR -ErrorAction Stop; git commit -m x' 'cd -ErrorAction Stop -Path DIR; git commit -m x'
      'Push-Location DIR -EA SilentlyContinue; git commit -m x')
  fi
  for COMMAND in "${FOLLOWED[@]}"; do
    if case_start "$TOOL: directory: \`${COMMAND//$'\n'/ ⏎ }\` is checked in DIR" adopted; then
      other_repos
      stage src/app.ts
      run_hook "$TOOL" "${COMMAND/DIR/\'$PLAIN\'}"
      assert_allow
      cd "$PLAIN" || exit 1
      run_hook "$TOOL" "${COMMAND/DIR/\'$CONFORMED\'}"
      assert_deny "$(deny_1 'src/other.ts')"
      case_end
    fi
  done

  # Each has a commit whose directory the hook can't work out.
  if [ "$TOOL" = Bash ]; then
    UNKNOWN=('git -C "$PWD" commit -m x' 'git -C $(pwd) commit -m x' 'git -C "$(git rev-parse --show-toplevel)" commit -m x'
      'git -C $(git rev-parse --show-toplevel) commit -m x' 'git -C `git rev-parse --show-toplevel` commit -m x'
      'git -C ~/repo commit -m x' 'cd "$REPO" && git commit -m x' 'cd $(git rev-parse --show-toplevel) && git commit -m x'
      'cd && git commit -m x' 'cd - && git commit -m x' 'cd no-such-dir; git commit -m x' 'popd; git commit -m x'
      'true || cd .. ; git commit -m x' 'cd .. || true; git commit -m x' 'true && cd ..; git commit -m x'
      'if false; then cd ..; fi; git commit -m x' 'if false; then
  echo
  cd ..
fi
git commit -m x' 'f() { cd ..; }; git commit -m x' 'cd .. | cat; git commit -m x' 'cd .. & git commit -m x'
      'cd .. || { echo no; }; git commit -m x' 'cd .. || { true || exit 1; }; git commit -m x'
      'cd .. || { git commit -m x; exit 1; }'
      'pushd .. ; true && popd; git commit -m x' 'pushd ..; popd +1; git commit -m x')
  else
    UNKNOWN=('git -C "$PWD" commit -m x' 'git -C $env:REPO commit -m x' 'git -C (Get-Location) commit -m x'
      'git -C (Resolve-Path .) commit -m x' 'Set-Location $env:REPO; git commit -m x'
      'Set-Location (Join-Path $a b); git commit -m x' 'cd "$(pwd)"; git commit -m x' 'Set-Location; git commit -m x'
      'Set-Location -StackName s; git commit -m x' 'Pop-Location; git commit -m x'
      'if ($false) { Set-Location .. }; git commit -m x'
      'Set-Location .. -ErrorAction $mode; git commit -m x')
  fi
  for COMMAND in "${UNKNOWN[@]}"; do
    if case_start "$TOOL: directory: \`${COMMAND//$'\n'/ ⏎ }\` can't be worked out" adopted; then
      other_repos
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_DIRECTORY"
      cd "$PLAIN" || exit 1
      run_hook "$TOOL" "$COMMAND"
      assert_allow
      case_end
    fi
  done

  if case_start "$TOOL: directory: a literal absolute path after an unknown one is followed" adopted; then
    other_repos
    stage src/app.ts
    run_hook "$TOOL" "cd \$SOMEWHERE; git -C '$CONFORMED' commit -m x"
    assert_deny "$(deny_1 'src/other.ts')"
    run_hook "$TOOL" "cd \$SOMEWHERE; git -C '$PLAIN' commit -m x"
    assert_allow
    run_hook "$TOOL" "cd \$SOMEWHERE; git -C src commit -m x"
    assert_deny "$DENY_DIRECTORY"
    case_end
  fi

  if case_start "$TOOL: directory: steps add up: cd, then a relative git -C" adopted; then
    other_repos
    run_hook "$TOOL" "cd '$CONFORMED/src'; git -C .. commit -m x"
    assert_deny "$(deny_1 'src/other.ts')"
    case_end
  fi

  if case_start "$TOOL: directory: a cd inside ( … ) ends with it" adopted; then
    other_repos
    stage src/app.ts
    run_hook "$TOOL" "(cd '$PLAIN'); git commit -m x"
    if [ "$TOOL" = Bash ]; then
      assert_deny "$(deny_1 'src/app.ts')"
    else
      assert_allow   # PowerShell's ( … ) keeps a change of location
    fi
    case_end
  fi

  if [ "$TOOL" = Bash ]; then
    for COMMAND in 'd=$( cd DIR && pwd ); git commit -m x' 'files=$( cd DIR; ls ); git commit -m x' \
      'd=$( echo; cd DIR ); git commit -m x' 'echo $( (cd .); cd DIR ); git commit -m x' \
      'd=` cd DIR && pwd `; git commit -m x' $'d=$(\n  cd DIR\n  pwd\n)\ngit commit -m x'; do
      if case_start "$TOOL: directory: the cd in \`${COMMAND//$'\n'/ ⏎ }\` ends with the substitution" adopted; then
        other_repos
        stage src/app.ts
        run_hook "$TOOL" "${COMMAND/DIR/\'$PLAIN\'}"
        assert_deny "$(deny_1 'src/app.ts')"
        cd "$PLAIN" || exit 1
        run_hook "$TOOL" "${COMMAND/DIR/\'$CONFORMED\'}"
        assert_allow
        case_end
      fi
    done

    if case_start "$TOOL: directory: a commit inside \`\$( … )\` is checked where its cd goes" adopted; then
      other_repos
      run_hook "$TOOL" "x=\$( cd '$CONFORMED'; git commit -m x )"
      assert_deny "$(deny_1 'src/other.ts')"
      case_end
    fi
  fi

  if [ "$TOOL" = Bash ]; then
    POPPED='pushd DIR >/dev/null; ls; popd >/dev/null; git commit -m x'
  else
    POPPED='Push-Location DIR; ls; Pop-Location; git commit -m x'
  fi
  if case_start "$TOOL: directory: \`$POPPED\` is checked where it started" adopted; then
    other_repos
    stage src/app.ts
    run_hook "$TOOL" "${POPPED/DIR/\'$PLAIN\'}"
    assert_deny "$(deny_1 'src/app.ts')"
    cd "$PLAIN" || exit 1
    run_hook "$TOOL" "${POPPED/DIR/\'$CONFORMED\'}"
    assert_allow
    case_end
  fi

  if case_start "$TOOL: directory: a second commit in an adopted repo isn't missed" adopted; then
    other_repos
    stage src/app.ts
    run_hook "$TOOL" "git -C '$PLAIN' commit -m x; git -C '$CONFORMED' commit -m x"
    assert_deny "$DENY_UNSEEABLE"
    run_hook "$TOOL" "git -C '$PLAIN' commit -m x; git commit -m x"
    assert_deny "$DENY_UNSEEABLE"
    run_hook "$TOOL" "git -C '$PLAIN' commit -m x; git -C '$PLAIN' commit -m x"
    assert_allow
    case_end
  fi

  # --- commits the hook can't fully see ---

  for COMMAND in 'git add src/app.ts && git commit -m "Add app"' 'git add . ; git commit -m "Add app"' \
    'git commit -a -m "Add app"' 'git commit -am "Add app"' 'git commit --all -m "Add app"' \
    'git commit -m "Add app" src/app.ts' 'git commit -m "Add app" -- src/app.ts' \
    'git commit --pathspec-from-file=paths.txt -m "Add app"'; do
    if case_start "$TOOL: unseeable: \`$COMMAND\` is denied with message 2" adopted; then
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
    if case_start "$TOOL: wrapped: a commit inside \`$COMMAND\` is still checked" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi
  done

  # --- substitutions: what the shell runs from one is checked like the commit alone ---

  # CMD stands for the commit.
  if [ "$TOOL" = Bash ]; then
    SUBSTITUTED=('x=$(CMD)' 'echo $(CMD)' 'out=$(CMD 2>&1)' 'if out=$(CMD); then echo ok; fi'
      'x="$(CMD)"' 'echo "$( CMD)"' 'x=$( CMD)' 'x=`CMD`' 'echo "`CMD`"' 'x=` CMD`' 'x=`CMD 2>&1`'
      'x=${y:-$(CMD)}' 'echo "$(echo "$(CMD)")"' 'x="$(cd . && CMD)"' $'x=$(\n  CMD # not a )\n)'
      $'cat <<EOF\n$(echo "$(CMD)")\nEOF' $'echo "$(cat <<EOF\n$(CMD)\nEOF\n)"')
    STAGED_INSIDE=('x=$(git add . && git commit -m x)' 'echo "$(git add .; git commit -m x)"'
      'git add . && x=$(git commit -m x)' 'x=`git add .`; git commit -m x')
    NOT_RUN=("echo '\$(git commit -m x)'" 'echo "\$(git commit -m x)"' 'echo "\`git commit -m x\`"'
      "echo '\`git commit -m x\`'" 'echo "$(echo git commit)"' $'cat <<\'EOF\'\n$(git commit -m x)\nEOF')
  else
    SUBSTITUTED=('$(CMD)' 'echo $(CMD)' '$out = $(CMD 2>&1)' 'if ($out = $(CMD)) { echo ok }'
      'echo "$(CMD)"' 'echo "$( CMD)"' '$x = @(CMD)' $'echo @"\n$(CMD)\n"@' 'echo "$(echo "$(CMD)")"')
    STAGED_INSIDE=('$x = $(git add .; git commit -m x)' 'echo "$(git add .; git commit -m x)"'
      'git add .; $x = @(git commit -m x)')
    # A backtick escapes here and runs nothing.
    NOT_RUN=("echo '\$(git commit -m x)'" 'echo "`$(git commit -m x)"' $'echo @\'\n$(git commit -m x)\n\'@'
      $'echo @"\n`$(git commit -m x)\n"@' 'x=`git commit -m x`' 'echo "`git commit -m x` "')
  fi
  for COMMAND in "${SUBSTITUTED[@]}"; do
    if case_start "$TOOL: substitution: \`${COMMAND//$'\n'/ ⏎ }\` is checked like the commit alone" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "${COMMAND/CMD/git commit -m \"Add app\"}"
      assert_deny "$(deny_1 'src/app.ts')"
      run_hook "$TOOL" "${COMMAND/CMD/git commit -m \"Rename helper\" -m \"$TRAILER\"}"
      assert_allow
      case_end
    fi
  done

  if case_start "smoke: $TOOL: substitution: an unspaced \`\$(git commit …)\` is checked" adopted; then
    stage src/app.ts
    run_hook "$TOOL" '$x = $(git commit -m "Add app")'
    assert_deny "$(deny_1 'src/app.ts')"
    run_hook "$TOOL" 'echo "$(git commit -m x)"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  for COMMAND in "${STAGED_INSIDE[@]}"; do
    if case_start "$TOOL: substitution: \`$COMMAND\` is denied with message 2" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_UNSEEABLE"
      case_end
    fi
  done

  for COMMAND in "${NOT_RUN[@]}"; do
    if case_start "$TOOL: substitution: \`${COMMAND//$'\n'/ ⏎ }\` holds no commit" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_allow
      # The same commit on a line of its own is seen. The blank line ends the
      # one a PowerShell backtick at the end continues.
      run_hook "$TOOL" "$COMMAND"$'\n\n''git commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi
  done

  # A substitution the hook can't find the end of doesn't hide what follows it.
  if [ "$TOOL" = Bash ]; then
    for COMMAND in 'x="$(echo $'\''it\'\''s'\'')"; git commit -m "Add app"' 'echo $'\''a\'\''b'\''; git commit -m "Add app"' \
      $'echo "$(cat <<EOF\nit\'s\nEOF)"; git commit -m "Add app"'; do
      if case_start "$TOOL: substitution: the commit after \`${COMMAND//$'\n'/ ⏎ }\` is still checked" adopted; then
        stage src/app.ts
        run_hook Bash "$COMMAND"
        assert_deny "$(deny_1 'src/app.ts')"
        case_end
      fi
    done
  fi

  # The word around a substitution stays one word, and what follows it is read.
  if case_start "$TOOL: substitution: the command around one is read whole" adopted; then
    stage src/app.ts
    for COMMAND in 'git -c user.name=$(whoami) commit -m "Add app"' 'echo $(date) done; git commit -m "Add app"' \
      'echo $(echo ")"); git commit -m "Add app"' 'echo $((1 + (2))); git commit -m "Add app"'; do
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$(deny_1 'src/app.ts')"
    done
    run_hook "$TOOL" 'git commit -m $(date)'
    assert_deny "$DENY_NO_MESSAGE"
    run_hook "$TOOL" 'git commit -m x $(echo src/app.ts)'
    assert_deny "$DENY_UNSEEABLE"
    case_end
  fi

  for COMMAND in "$STAGE_THEN_COMMIT" \
    'git stash push -- docs/requirements/auth.md; git commit -m "Add app"' \
    'GIT_INDEX_FILE=other.index git commit -m "Add app"' \
    'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour"; git commit -m "Add app"' \
    'git commit --amen --no-edit' 'git commit --pathspec-from=paths.txt -m "Add app"' 'git commit -p -m "Add app"'; do
    if case_start "$TOOL: unseeable: \`$COMMAND\` is denied with message 2" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_UNSEEABLE"
      case_end
    fi
  done

  if case_start "smoke: $TOOL: unseeable: \`git commit -am\` is denied with message 2" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -am "Add app"'
    assert_deny "$DENY_UNSEEABLE"
    case_end
  fi

  if case_start "smoke: $TOOL: message: \`git commit\` alone is denied with message 3" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit'
    assert_deny "$DENY_NO_MESSAGE"
    case_end
  fi

  # --- redirections: a plain one is the shell's, and any other is unseeable ---

  if [ "$TOOL" = Bash ]; then
    REDIRECTIONS=('2>&1' '2>&1 | tail -5' '2>&1|tail -5' '>/dev/null' '> out.log' '>>out.log 2>&1' \
      '&>out.log' '&>> out.log' '>| out.log' '2>/dev/null >&2' '< /dev/null' '> "out $PWD.log"')
    HIDDEN=('>$(git add .; echo out.log)' '>`git add .`' '> >(git add .)' '>out.log>(git add .)' \
      '2>&1 src/app.ts' '> out.log src/app.ts' '"2">out.log' '<<< src/app.ts' '2&>out.log' \
      $'2>\\\n&1 src/app.ts' '>{out src/app.ts' '>out} src/app.ts' "> \$'a\\'' src/app.ts" \
      $'>\f src/app.ts' '99>out.log' '٣>out.log' '> "$(git add .)"')
  else
    REDIRECTIONS=('2>&1' '2>&1 | Select-Object -Last 5' '2>$null' '> out.log' '>>out.log' '*>out.log' '*>&1')
    HIDDEN=('>$(git add .; echo out.log)' '2>&1 src/app.ts' '> out.log src/app.ts' '"2">out.log' \
      '2>&1src/app.ts' '> "out.log"src/app.ts' "> 'out.log'src/app.ts" '> (git add -v .)' \
      '>@(./stage.ps1)' $'> `\r\n out.log src/app.ts' '> "$(git add .)"' '> "out” src/app.ts "')
  fi
  for REDIRECTION in "${REDIRECTIONS[@]}"; do
    if case_start "$TOOL: redirection: \`git commit … $REDIRECTION\` is checked like the commit alone" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "git commit -m \"Add app\" $REDIRECTION"
      assert_deny "$(deny_1 'src/app.ts')"
      run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"$TRAILER\" $REDIRECTION"
      assert_allow
      case_end
    fi
  done

  for COMMAND in "${HIDDEN[@]}"; do
    # A case's name is one line, so a line break in the command shows as a space.
    if case_start "$TOOL: redirection: \`git commit … ${COMMAND//[$'\r\n']/ }\` is still denied with message 2" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"$TRAILER\" $COMMAND"
      assert_deny "$DENY_UNSEEABLE"
      case_end
    fi
  done

  if case_start "smoke: $TOOL: redirection: \`git commit … 2>&1 | tail\` with a trailer passes" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"$TRAILER\" 2>&1 | tail -5"
    assert_allow
    case_end
  fi

  if case_start "$TOOL: redirection: < and > in a quoted message stay in it" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m \"Map a -> b, 2>&1\" -m \"Requirements: unchanged — a -> b is a pure rename\""
    assert_allow
    case_end
  fi

  # --- comments: the shell drops them, so nothing in one counts ---

  if case_start "smoke: $TOOL: comment: \`git commit … # comment\` is checked like the commit alone" adopted; then
    stage src/app.ts
    for TAIL in "# it's done" "2>&1 # it's done" ";# it's done"; do
      run_hook "$TOOL" "git commit -m \"Add app\" $TAIL"
      assert_deny "$(deny_1 'src/app.ts')"
      run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"$TRAILER\" $TAIL"
      assert_allow
    done
    case_end
  fi

  if [ "$TOOL" = Bash ]; then
    COMMENTED=($'# don\'t skip this\ngit commit -m "Add app"' $'echo ok # it\'s fine\ngit commit -m "Add app"' \
      $'# split \\\ngit commit -m "Add app"')
    NOT_COMMENTS=('echo a#b; git commit -m "Add app"' 'echo ${#x}; git commit -m "Add app"' \
      'echo \# ; git commit -m "Add app"' 'echo ${x:- #}; git commit -m "Add app"' 'echo ${x:-a #b}; git commit -m "Add app"')
  else
    COMMENTED=($'# don\'t skip this\ngit commit -m "Add app"' $'<# don\'t\n  skip this #>\ngit commit -m "Add app"' \
      $'<# don\'t #> git commit -m "Add app"')
    NOT_COMMENTS=('echo a#b; git commit -m "Add app"' 'echo `# ; git commit -m "Add app"')
  fi
  for COMMAND in "${COMMENTED[@]}" "${NOT_COMMENTS[@]}"; do
    if case_start "$TOOL: comment: the commit in \`${COMMAND//$'\n'/ ⏎ }\` is still checked" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi
  done

  for COMMAND in 'echo hi # ; git commit -m "Add app"' $'# git commit -m "Add app"\ngit status' \
    'git log -1 # then git commit -a'; do
    if case_start "$TOOL: comment: \`${COMMAND//$'\n'/ ⏎ }\` holds no commit" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "$COMMAND"
      assert_allow
      # The same commit on a line of its own is seen.
      run_hook "$TOOL" "$COMMAND"$'\n''git commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi
  done

  if [ "$TOOL" = PowerShell ]; then
    if case_start "$TOOL: comment: a commit inside \`<# … #>\` isn't one" adopted; then
      stage src/app.ts
      run_hook "$TOOL" $'<#\ngit commit -m "Add app"\n#>\ngit status'
      assert_allow
      run_hook "$TOOL" $'<#\nnot this one\n#>\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi

    if case_start "$TOOL: comment: a \`<#\` that never closes is still denied with message 2" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"$TRAILER\" <# src/app.ts"
      assert_deny "$DENY_UNSEEABLE"
      case_end
    fi
  fi

  # --- continuations: a command split over lines is one command ---

  if [ "$TOOL" = Bash ]; then CONT='\'; else CONT='`'; fi
  if case_start "smoke: $TOOL: continuation: a commit split with \`$CONT\` is checked like the commit on one line" adopted; then
    stage src/app.ts
    NL=$'\n'
    run_hook "$TOOL" "git $CONT${NL}commit $CONT${NL}  -m \"Add app\" $CONT${NL}  2>&1"
    assert_deny "$(deny_1 'src/app.ts')"
    run_hook "$TOOL" "git $CONT${NL}commit $CONT${NL}  -m \"Rename helper\" $CONT${NL}  -m \"$TRAILER\""
    assert_allow
    if [ "$TOOL" = PowerShell ]; then
      run_hook "$TOOL" "git commit $CONT"$'\r\n'"  -m \"Rename helper\" -m \"$TRAILER\""
      assert_allow
    fi
    case_end
  fi

  if case_start "$TOOL: continuation: a path on the next line is still denied with message 2" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"$TRAILER\" $CONT"$'\n'"  src/app.ts"
    assert_deny "$DENY_UNSEEABLE"
    case_end
  fi

  # --- heredocs: a body is text for the command, not commands ---

  if [ "$TOOL" = Bash ]; then
    if case_start "smoke: $TOOL: heredoc: an apostrophe in an earlier body doesn't hide the commit" adopted; then
      stage src/app.ts
      for OPENER in "<<'EOF'" '<<"EOF"' '<<\EOF' '<<EOF' '<< EOF'; do
        run_hook Bash "cat > notes.txt $OPENER"$'\nit\'s done\nEOF\ngit commit -m "Add app"'
        assert_deny "$(deny_1 'src/app.ts')"
      done
      run_hook Bash $'cat <<-EOF > notes.txt\n\tit\'s done\n\tEOF\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      run_hook Bash $'cat <<A <<B; echo \\\nok\nit\'s\nA\ndon\'t\nB\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      run_hook Bash $'cat <<\'EOF\'\r\nit\'s done\r\nEOF\r\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      run_hook Bash $'x=$(cat <<\'EOF\'\nit\'s done\nEOF\n)\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi

    if case_start "$TOOL: heredoc: \`git commit\` in a body isn't a commit" adopted; then
      stage src/app.ts
      run_hook Bash $'cat > notes.md <<\'EOF\'\nThen run:\ngit commit -m "Add app"\n$(git commit) `git commit`\nEOF\ngit status'
      assert_allow
      run_hook Bash $'cat > notes.md <<EOF\nThen run:\ngit commit -m "Add app"\n\\$(git commit) \\`git commit\\`\nEOF'
      assert_allow
      # The commit after the body's closing line is one.
      run_hook Bash $'cat > notes.md <<\'EOF\'\ngit commit -a\nEOF\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi

    if case_start "$TOOL: heredoc: a commit an unquoted body runs is still checked" adopted; then
      stage src/app.ts
      for BODY in '$(git commit -m "Add app")' 'at `git commit -m "Add app"`' "it's \$(git commit -m \"Add app\")"; do
        run_hook Bash $'cat <<EOF\n'"$BODY"$'\nEOF'
        assert_deny "$(deny_1 'src/app.ts')"
      done
      run_hook Bash $'cat <<EOF\nit\'s $(date)\nEOF\ngit commit -m "Add app"'
      assert_deny "$(deny_1 'src/app.ts')"
      case_end
    fi

    # Where no body can be told apart, the lines are read as commands.
    for COMMAND in $'echo $((x << 2))\ngit commit -m "Add app"' $'cat <<EOF\ngit commit -m "Add app"' \
      $'echo "<<EOF"\ngit commit -m "Add app"\nEOF' $'# <<EOF\ngit commit -m "Add app"\nEOF' \
      $'cat <<<EOF\ngit commit -m "Add app"\nEOF'; do
      if case_start "$TOOL: heredoc: the commit in \`${COMMAND//$'\n'/ ⏎ }\` is still checked" adopted; then
        stage src/app.ts
        run_hook Bash "$COMMAND"
        assert_deny "$(deny_1 'src/app.ts')"
        case_end
      fi
    done

    # feed <commit command> <opener> <message> [<closing line>]: run the commit
    # with a heredoc holding the message on the lines after it.
    feed() { run_hook Bash "$1 $2"$'\n'"$3"$'\n'"${4-EOF}"; }
    BARE=$'Rename helper\n\nSays "why", it\'s done.'
    TRAILED="$BARE"$'\n\n'"$TRAILER"

    # A case per option: together they are the slowest of the smoke cases, and
    # apart they run side by side.
    for OPTION in '-F -' '-qF -' '--file=-'; do
      if case_start "smoke: $TOOL: heredoc: the message of a commit fed by one is read, $OPTION" adopted; then
        stage src/app.ts
        for OPENER in "<<'EOF'" '<<"EOF"' '<<\EOF' '<<EOF' "<<-'EOF'" '<<-"EOF"' '<<-\EOF' '<<-EOF'; do
          CLOSE=EOF
          case "$OPENER" in '<<-'*) CLOSE=$'\tEOF' ;; esac
          feed "git commit $OPTION" "$OPENER" "$TRAILED" "$CLOSE"
          assert_allow
          feed "git commit $OPTION" "$OPENER" "$BARE" "$CLOSE"
          assert_deny "$(deny_1 'src/app.ts')"
        done
        case_end
      fi
    done

    if case_start "smoke: $TOOL: heredoc: a fed message with tabs stripped, or CRLF line ends, is read" adopted; then
      stage src/app.ts
      # <<- strips the tabs, so an indented message has its trailer.
      feed 'git commit -F -' "<<-'EOF'" $'\tRename helper\n\t\n\t'"$TRAILER" $'\tEOF'
      assert_allow
      run_hook Bash $'git commit -F - <<\'EOF\' 2>&1 | tail -5\r\nRename helper\r\n\r\n'"$TRAILER"$'\r\nEOF\r\ngit log -1'
      assert_allow
      case_end
    fi

    if case_start "$TOOL: heredoc: a commit fed by one passes with an area file" restored; then
      echo 'More.' >> docs/requirements/auth.md
      git add docs/requirements/auth.md
      stage src/app.ts
      feed 'git commit -F -' "<<'EOF'" "$BARE"
      assert_allow
      case_end
    fi

    if case_start "$TOOL: heredoc: a fed message the shell would expand is denied with message 3" adopted; then
      stage src/app.ts
      for BODY in 'Requirements: unchanged — $a $b $c' 'Requirements: unchanged — ${reason} and more' \
        'Requirements: unchanged — $(date) and more' 'Requirements: unchanged — `date` and more' \
        'Requirements: unchanged — $[1+1] and more' 'Requirements: unchanged — a \$ sign' \
        'Requirements: unchanged — a \\ slash' 'Requirements: unchanged — a split\'$'\n''line'; do
        feed 'git commit -F -' '<<EOF' $'Rename helper\n\n'"$BODY"
        assert_deny "$DENY_NO_MESSAGE"
      done
      # What the shell leaves alone is read: a lone $ or backslash, and
      # anything under a quoted delimiter.
      feed 'git commit -F -' '<<EOF' $'Rename helper\n\nRequirements: unchanged — costs $ 5 in C:\\tmp'
      assert_allow
      feed 'git commit -F -' "<<'EOF'" $'Rename helper\n\nRequirements: unchanged — $a `b` \\$ kept'
      assert_allow
      case_end
    fi

    for COMMAND in "echo \"$TRAILER\" | git commit -F -" "git commit -F - <<< \"$TRAILER\"" \
      "git commit -F - <<<'$TRAILER'" 'git commit -F - < msg.txt'; do
      if case_start "$TOOL: heredoc: other standard input, \`$COMMAND\`, is denied with message 3" adopted; then
        stage src/app.ts
        printf 'Rename helper\n\n%s\n' "$TRAILER" > msg.txt
        run_hook Bash "$COMMAND"
        assert_deny "$DENY_NO_MESSAGE"
        case_end
      fi
    done

    if case_start "$TOOL: heredoc: one that isn't plainly the commit's standard input is denied" adopted; then
      stage src/app.ts
      # No closing line.
      run_hook Bash "git commit -F - <<'EOF'"$'\n'"$TRAILED"
      assert_deny "$DENY_NO_MESSAGE"
      # A second redirection of standard input.
      for COMMAND in "git commit -F - <<'EOF' < msg.txt" "git commit -F - < msg.txt <<'EOF'" \
        "git commit -F - <<'EOF' 0< msg.txt" "git commit -F - <<'EOF' <<< x"; do
        feed "$COMMAND" '' "$TRAILED"
        assert_deny "$DENY_NO_MESSAGE"
      done
      run_hook Bash $'git commit -F - <<A <<\'EOF\'\nx\nA\n'"$TRAILED"$'\nEOF'
      assert_deny "$DENY_NO_MESSAGE"
      # A second one glued to a word, or one the parser doesn't recognise.
      for COMMAND in "git commit -F - <<'EOF' -uno<msg.txt" "git commit -F - <<'EOF' -uno<<<x" \
        "git commit -F - <<'EOF' --date=now<msg.txt" "git commit -F - <<'EOF' --date <>msg.txt"; do
        feed "$COMMAND" '' "$TRAILED"
        assert_deny "$DENY_NO_MESSAGE"
      done
      run_hook Bash $'git commit -F - <<\'EOF\' -uno<<\'B\'\n'"$TRAILED"$'\nEOF\nother\nB'
      assert_deny "$DENY_NO_MESSAGE"
      # Bash may end the body before the line the hook would: at EOF) inside a
      # substitution, or past a closing line that differs in its CR.
      run_hook Bash $'x=$( git commit -F - <<\'EOF\'\nSubject\nEOF)\n: <<X\n\n'"$TRAILER"$'\nEOF\nX'
      assert_deny "$DENY_NO_MESSAGE"
      run_hook Bash $'git commit -F - <<\'EOF\'\n'"$TRAILED"$'\nEOF\r\nmore\nEOF'
      assert_deny "$DENY_NO_MESSAGE"
      run_hook Bash $'git commit -F - <<\'EOF\'\r\n'"$TRAILED"$'\nEOF\nmore\r\nEOF\r\n'
      assert_deny "$DENY_NO_MESSAGE"
      # On the block around the commit, or on another command.
      feed '{ git commit -F -; }' "<<'EOF'" "$TRAILED"
      assert_deny "$DENY_NO_MESSAGE"
      # Another file descriptor, or a commit that reads no standard input.
      for COMMAND in 'git commit -F - 3<<' 'git commit -m "Rename helper" <<' 'git commit -F msg.txt <<'; do
        feed "$COMMAND'EOF'" '' "$TRAILED"
        assert_deny "$DENY_UNSEEABLE"
      done
      case_end
    fi

    if case_start "$TOOL: heredoc: a fed commit that can't be fully seen is denied with message 2" adopted; then
      stage src/app.ts
      for COMMAND in 'git commit -F - src/app.ts' 'git commit -a -F -' 'git add . && git commit -F -' \
        'git commit -F - -- src/app.ts'; do
        feed "$COMMAND" "<<'EOF'" "$TRAILED"
        assert_deny "$DENY_UNSEEABLE"
      done
      case_end
    fi
  fi

  if case_start "$TOOL: unseeable: option values aren't taken for paths" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit --author "A U Thor <a@example.com>" --date now --cleanup strip -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour"'
    assert_allow
    case_end
  fi

  # --- where the message comes from ---

  for COMMAND in 'git commit' 'git commit -v' 'git commit -c HEAD'; do
    if case_start "$TOOL: message: \`$COMMAND\` is denied with message 3" adopted; then
      stage tests/a.py
      run_hook "$TOOL" "$COMMAND"
      assert_deny "$DENY_NO_MESSAGE"
      case_end
    fi
  done

  if case_start "$TOOL: message: -F reads the message from that file" adopted; then
    stage src/app.ts
    printf 'Rename helper\n\nRequirements: unchanged — pure rename, no behaviour\n' > msg.txt
    run_hook "$TOOL" 'git commit -F msg.txt'
    assert_allow
    printf 'Rename helper\n' > msg.txt
    run_hook "$TOOL" 'git commit --file=msg.txt'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: message: -F with CRLF line endings reads the same" adopted; then
    stage src/app.ts
    printf 'Rename helper\r\n\r\nRequirements: unchanged — pure rename, no behaviour\r\n' > msg.txt
    run_hook "$TOOL" 'git commit -F msg.txt'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: message: -F - (stdin) is denied with message 3" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -F -'
    assert_deny "$DENY_NO_MESSAGE"
    case_end
  fi

  if case_start "$TOOL: message: -C reads that commit's message" adopted; then
    git commit -q --allow-empty -m 'Earlier' -m 'Requirements: unchanged — pure rename, no behaviour'
    git commit -q --allow-empty -m 'Latest'
    stage src/app.ts
    run_hook "$TOOL" 'git commit -C HEAD~1'
    assert_allow
    run_hook "$TOOL" 'git commit -C HEAD'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: message: --no-edit counts as having the message" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit --no-edit'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: message: --trailer adds to the message" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" --trailer "Requirements: unchanged — pure rename, no behaviour"'
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: message: the tool's own multi-line form is read" adopted; then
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

  if case_start "$TOOL: message: the multi-line form with the trailer above the attribution lines passes" adopted; then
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
    assert_allow
    case_end
  fi

  if case_start "$TOOL: message: the multi-line form with prose after the trailer is denied" adopted; then
    stage src/app.ts
    if [ "$TOOL" = Bash ]; then
      run_hook "$TOOL" 'git commit -m "$(cat <<'\''EOF'\''
Add app

Requirements: unchanged — pure rename, no behaviour

Some closing prose.
EOF
)" && git log -1'
    else
      run_hook "$TOOL" "git commit -m @'
Add app

Requirements: unchanged — pure rename, no behaviour

Some closing prose.
'@; git log -1"
    fi
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: message: a variable the shell would expand is denied with message 3" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — $a $b $c"'
    assert_deny "$DENY_NO_MESSAGE"
    case_end
  fi

  if case_start "$TOOL: message: a -C value can't smuggle in an option" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -C --output=written.txt'
    if [ "$HOOK_STATUS" -eq 0 ]; then fail "expected the hook to fail on a bad -C value"; fi
    if [ -e written.txt ]; then fail "the -C value ran as an option"; fi
    case_end
  fi

  if case_start "$TOOL: message: --trailer joins an existing trailer paragraph" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour" --trailer "Co-Authored-By: Someone <s@example.com>"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: message: a 'Requirements:' line that isn't the trailer gets message 1" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Fix" -m "Requirements: none of the above apply here"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if [ "$TOOL" = Bash ]; then
    if case_start "$TOOL: message: an unquoted heredoc with nothing to expand is read" adopted; then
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

    if case_start "$TOOL: message: a heredoc with CRLF line endings is read" adopted; then
      stage src/app.ts
      run_hook "$TOOL" $'git commit -m "$(cat <<\'EOF\'\r\nRename helper\r\n\r\nRequirements: unchanged \xe2\x80\x94 pure rename, no behaviour\r\nEOF\r\n)"'
      assert_allow
      case_end
    fi
  else
    if case_start "$TOOL: message: PowerShell quoting: '' and backtick escapes" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "git commit -m 'Rename helper' -m 'Requirements: unchanged — it''s a pure rename'"
      assert_allow
      run_hook "$TOOL" 'git commit -m "Rename helper`n`nRequirements: unchanged — pure rename, no behaviour"'
      assert_allow
      case_end
    fi
  fi

  # --- amend ---

  if case_start "$TOOL: amend: checks HEAD~1..index, not just what's newly staged" adopted; then
    stage src/app.ts
    git commit -q -m 'Add app'
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: amend: without a new message, HEAD's message is used" adopted; then
    stage src/app.ts
    git commit -q -m 'Rename helper' -m 'Requirements: unchanged — pure rename, no behaviour'
    stage src/util.ts
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_allow
    run_hook "$TOOL" 'git commit --amend'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: amend: a new message replaces HEAD's" adopted; then
    stage src/app.ts
    git commit -q -m 'Rename helper' -m 'Requirements: unchanged — pure rename, no behaviour'
    run_hook "$TOOL" 'git commit --amend -m "Rename helper"'
    assert_deny "$(deny_1 'src/app.ts')"
    case_end
  fi

  if case_start "$TOOL: amend: an area file in HEAD counts" adopted; then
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

  if case_start "$TOOL: trailer: other trailers after it in its paragraph still count" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour
Co-Authored-By: Someone <someone@example.com>"'
    assert_allow
    case_end
  fi

  for DASH in '-' '--'; do
    if case_start "$TOOL: trailer: \`$DASH\` is accepted in place of the em dash" adopted; then
      stage src/app.ts
      run_hook "$TOOL" "git commit -m \"Rename helper\" -m \"Requirements: unchanged $DASH pure rename, no behaviour\""
      assert_allow
      case_end
    fi
  done

  if case_start "$TOOL: trailer: a mention earlier in the body is denied with message 4" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename, no behaviour" -m "More notes here." -m "Co-Authored-By: Someone <someone@example.com>"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: one in a final paragraph that also holds prose is denied with message 4" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Some closing prose.
Requirements: unchanged — pure rename, no behaviour"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: as the subject line alone it is not a closing paragraph, message 4" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Requirements: unchanged — pure rename, no behaviour"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "smoke: $TOOL: trailer: a reason under three words is denied with message 4" adopted; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "Rename helper" -m "Requirements: unchanged — pure rename"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: an area file makes a bad trailer irrelevant" adopted; then
    stage src/app.ts docs/requirements/auth.md
    run_hook "$TOOL" 'git commit -m "Add login" -m "Requirements: unchanged — no"'
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: restored: a trailer naming an active requirement passes" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: restored: a trailer naming an unknown requirement is denied" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-009"'
    assert_deny 'The restored trailer names req-aut-009, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a trailer naming a retired requirement is denied" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-002"'
    assert_deny 'The restored trailer names req-aut-002, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a requirement with a plain heading and Status: retired is denied" restored; then
    printf '# Auth\n\n## Requirements\n\n### req-aut-004: Lock\n\nThe system shall lock.\n\n- Status: retired\n' > docs/requirements/auth.md
    git add docs/requirements/auth.md
    git commit -q -m 'Retire by status'
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004"'
    assert_deny 'The restored trailer names req-aut-004, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  # A requirement with no Status line stays active, whatever a later one says.
  if case_start "$TOOL: restored: a proposed, approved or implemented requirement passes" restored; then
    printf '# Auth\r\n\r\n## Requirements\r\n\r\n### req-aut-005: A\r\n\r\n- Status: proposed\r\n\r\n### req-aut-006: B\r\n\r\n- Status: approved\r\n\r\n### req-aut-007: C\r\n\r\n- Status: implemented\r\n\r\n### req-aut-008: D\r\n\r\n### req-aut-009: E\r\n\r\n- Status: retired\r\n' > docs/requirements/auth.md
    git add docs/requirements/auth.md
    git commit -q -m 'Statuses'
    stage src/app.ts
    for ID in 005 006 007 008; do
      run_hook "$TOOL" "git commit -m \"fix(app): obey\" -m \"Requirements: restored — req-aut-$ID\""
      assert_allow
    done
    case_end
  fi

  if case_start "$TOOL: restored: an ID that appears only as an example in README.md is denied" restored; then
    stage src/app.ts
    printf '### req-aut-003: Example\n' >> docs/requirements/README.md
    git add docs/requirements/README.md
    git commit -q -m 'Example'
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-003"'
    assert_deny 'The restored trailer names req-aut-003, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a requirement outside the area file the Area table gives for its code is denied" restored; then
    printf '# Billing\n\n## Requirements\n\n### req-aut-007: Elsewhere\n\n### req-bil-001: Charge\n' > docs/requirements/billing.md
    git add docs/requirements/billing.md
    git commit -q -m 'Add billing'
    stage src/app.ts
    for ID in req-aut-007 req-bil-001; do
      run_hook "$TOOL" "git commit -m \"fix(app): obey\" -m \"Requirements: restored — $ID\""
      assert_deny "The restored trailer names $ID, which is not an active requirement in docs/requirements/. Name the requirement the fix restores."
    done
    case_end
  fi

  if case_start "$TOOL: restored: an area file that can't be parsed denies with the parse error" restored; then
    printf '# Auth\n\n### req-aut-004: Lock\n\n### req-aut-005 No colon\n' > docs/requirements/auth.md
    git add docs/requirements/auth.md
    git commit -q -m 'Break the heading'
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004"'
    assert_deny "Drift check can't look up req-aut-004, which the restored trailer names: its area file at HEAD can't be parsed (docs/requirements/auth.md:5: cannot parse requirement heading: ### req-aut-005 No colon). Fix that file, commit the fix, then make this commit."
    case_end
  fi

  if case_start "$TOOL: restored: a table row naming a file that isn't an area file holds nothing" restored; then
    mkdir -p docs/requirements/sub
    printf '# Sub\n\n### req-sub-001: Nested\n' > docs/requirements/sub/sub.md
    printf '# Outside\n\n### req-out-001: Outside\n' > docs/outside.md
    printf '# Text\n\n### req-txt-001: Text\n' > docs/requirements/notes.txt
    printf '# Requirements\n\n### req-rea-001: Example\n\n## Areas\n\n| Code | Area | File | Scope |\n|---|---|---|---|\n| rea | R | README.md | x |\n| sub | S | sub/sub.md | x |\n| out | O | ../outside.md | x |\n| txt | T | notes.txt | x |\n' > docs/requirements/README.md
    git add docs
    git commit -q -m 'Odd rows'
    stage src/app.ts
    for ID in req-rea-001 req-sub-001 req-out-001 req-txt-001; do
      run_hook "$TOOL" "git commit -m \"fix(app): obey\" -m \"Requirements: restored — $ID\""
      assert_deny "The restored trailer names $ID, which is not an active requirement in docs/requirements/. Name the requirement the fix restores."
    done
    case_end
  fi

  if case_start "$TOOL: restored: a number that isn't three digits is accepted" restored; then
    printf '# Auth\n\n### req-aut-1000: Past 999\n\n### req-aut-7: Short\n' > docs/requirements/auth.md
    git add docs/requirements/auth.md
    git commit -q -m 'Wide IDs'
    stage src/app.ts
    for ID in req-aut-1000 req-aut-7; do
      run_hook "$TOOL" "git commit -m \"fix(app): obey\" -m \"Requirements: restored — $ID\""
      assert_allow
    done
    run_hook "$TOOL" 'git commit -m "fix(app): obey" -m "Requirements: restored — req-aut-100"'
    assert_deny 'The restored trailer names req-aut-100, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a trailer with no ID is denied" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — the lock requirement"'
    assert_deny "$DENY_RESTORED"
    case_end
  fi

  if case_start "$TOOL: restored: a trailer with prose after it is denied" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004" -m "Some closing prose."'
    assert_deny "$DENY_RESTORED"
    case_end
  fi

  if case_start "$TOOL: restored: a hyphen or double hyphen stands in for the em dash" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored - req-aut-004"'
    assert_allow
    git reset -q --soft HEAD
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored -- req-aut-004"'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: restored: several IDs must each be active" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004
Requirements: restored — req-aut-004"'
    assert_allow
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: restored — req-aut-004
Requirements: restored — req-aut-009"'
    assert_deny 'The restored trailer names req-aut-009, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
    case_end
  fi

  if case_start "$TOOL: restored: a bad unchanged trailer beside a restored one is still denied" restored; then
    stage src/app.ts
    run_hook "$TOOL" 'git commit -m "fix(app): obey lock" -m "Requirements: unchanged — no
Requirements: restored — req-aut-004"'
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: restored: amend reads active requirements from HEAD" restored; then
    stage src/app.ts
    git commit -q -m 'Fix' -m 'Requirements: restored — req-aut-004'
    stage src/app.ts
    run_hook "$TOOL" 'git commit --amend --no-edit'
    assert_allow
    case_end
  fi

  if case_start "$TOOL: trailer: unchanged and restored count in any closing paragraph" restored; then
    stage src/app.ts
    for LINE in "$TRAILER" 'Requirements: unchanged (aut) — pure rename, no behaviour' 'Requirements: restored — req-aut-004'; do
      run_hook "$TOOL" "git commit -m 'Fix' -m 'Body.' -m '$LINE' -m 'Co-Authored-By: A <a@example.com>' -m 'Claude-Session: https://example.com/s'"
      assert_allow
      run_hook "$TOOL" "git commit -m 'Fix' -m 'Refs: 12' -m '$LINE' -m 'Co-Authored-By: A <a@example.com>'"
      assert_allow
    done
    case_end
  fi

  if case_start "$TOOL: trailer: a bad trailer in a closing paragraph above the last is denied" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m 'Fix' -m 'Requirements: unchanged — pure rename' -m 'Co-Authored-By: A <a@example.com>'"
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: the subject is never a closing paragraph" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m '$TRAILER' -m 'Co-Authored-By: A <a@example.com>'"
    assert_deny "$DENY_TRAILER"
    case_end
  fi

  if case_start "$TOOL: trailer: --trailer joins the last closing paragraph, and both count" adopted; then
    stage src/app.ts
    run_hook "$TOOL" "git commit -m 'Fix' -m '$TRAILER' -m 'Co-Authored-By: A <a@example.com>' --trailer 'Claude-Session: https://example.com/s'"
    assert_allow
    run_hook "$TOOL" "git commit -m 'Fix' -m 'Co-Authored-By: A <a@example.com>' --trailer '$TRAILER'"
    assert_allow
    case_end
  fi

  if case_start "smoke: $TOOL: a hook crash exits non-zero instead of allowing" adopted; then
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
  if case_start "exempt ${GROUP,,}: a commit staging only ${FILES[*]} passes without a trailer" adopted; then
    stage "${FILES[@]}"
    run_hook Bash 'git commit -m "Tidy"'
    assert_allow
    case_end
  fi
  unset -n FILES
done

if case_start "exempt tests: a *.spec.* file in a nested directory passes without a trailer" adopted; then
  stage packages/web/src/components/button/button.spec.tsx
  run_hook Bash 'git commit -m "Tidy"'
  assert_allow
  case_end
fi

# A rename is checked under both names, so moving a source file to an exempt
# path can't drop it from the check.
for MOVED in src/app.md tests/app.py docs/app.py; do
  if case_start "smoke: rename: src/app.py moved to $MOVED is denied, naming the old path" adopted; then
    write_and_stage src/app.py 'print("app")'
    commit_side 'Add app'
    mkdir -p "$(dirname "$MOVED")"
    git mv src/app.py "$MOVED"
    # The default diff reports this as a rename, under the new name alone.
    [ "$(git diff --cached --name-status | cut -c1)" = R ] || fail "the move should be staged as a rename"
    run_hook Bash 'git commit -m "Move app"'
    assert_deny "$(deny_1 'src/app.py')"
    case_end
  fi
done

# Input with no "commit" in it exits before perl or git starts: with both
# failing on the hook's PATH, it is still a silent allow.
run_hook_without_tools() {
  local shim="$REPO.shim" path="$PATH" tool
  mkdir -p "$shim"
  for tool in perl git; do
    printf '#!/usr/bin/env bash\nexit 1\n' > "$shim/$tool"
    chmod +x "$shim/$tool"
  done
  PATH="$shim:$PATH"
  HOOK_STDOUT="$(printf '{"tool_name":"Bash","cwd":".","tool_input":{"command":"%s"}}' "$1" | bash "$HOOK" 2>/dev/null)"
  HOOK_STATUS=$?
  PATH="$path"
  decode_output
}

if case_start "smoke: early exit: input with no \"commit\" in it is allowed with perl and git failing" adopted; then
  stage src/app.ts
  run_hook_without_tools 'ls -la'
  assert_allow
  # The shims are on the hook's PATH: a commit reaches one, and fails.
  run_hook_without_tools 'git commit'
  assert_failed
  case_end
fi

# The hook can't tell such input from a commit, so it must not exit early.
for INPUT in '' '{"tool_name":"Bash","tool_input":{"command":"git com'; do
  if case_start "early exit: cut-off input '$INPUT' blocks" adopted; then
    HOOK_STDOUT="$(printf '%s' "$INPUT" | bash "$HOOK" 2>/dev/null)"
    HOOK_STATUS=$?
    assert_failed
    case_end
  fi
done

# cat hands over input that looks whole, then fails.
if case_start "early exit: a failure to read the input blocks" adopted; then
  mkdir -p "$REPO.shim"
  printf '#!/usr/bin/env bash\nprintf "{}"\nexit 1\n' > "$REPO.shim/cat"
  chmod +x "$REPO.shim/cat"
  HOOK_STDOUT="$(PATH="$REPO.shim:$PATH" bash "$HOOK" </dev/null 2>/dev/null)"
  HOOK_STATUS=$?
  assert_failed
  case_end
fi

# plugin_copy <dir>: the hook and lib/, as installed.
plugin_copy() {
  mkdir -p "$1/hooks"
  cp "$HOOK" "$1/hooks/"
  cp -r "$ROOT/lib" "$1/"
}

# The test-file patterns come from lib/test-patterns.gitignore. A copy of the
# hook whose lib/ lacks a readable one must deny a source commit, not allow it.
for BROKEN in missing unreadable; do
  if case_start "test patterns $BROKEN: a commit staging a test file is denied" adopted; then
    PLUGIN="$WORK/plugin-$BROKEN"
    plugin_copy "$PLUGIN"
    rm "$PLUGIN/lib/test-patterns.gitignore"
    # A directory in the file's place: it exists, but cat can't read it.
    [ "$BROKEN" = unreadable ] && mkdir "$PLUGIN/lib/test-patterns.gitignore"
    stage tests/a.py
    HOOK="$PLUGIN/hooks/drift-check.sh" run_hook Bash 'git commit -m "Tidy"'
    assert_deny "Drift check can't read its test-file patterns (lib/test-patterns.gitignore in the plugin). Reinstall the plugin."
    case_end
  fi
done

# assert_broken_program <file>: the hook blocked, saying it can't read lib/<file>.
# Exit 2 is Claude Code's deny, with stderr, here in $REPO.err, as the reason.
assert_broken_program() {
  local want got
  [ "$HOOK_STATUS" -eq 2 ] || fail "expected exit 2, got $HOOK_STATUS ($DECISION)"
  want="Drift check can't read its program file (lib/$1 in the plugin). Reinstall the plugin."
  got="$(cat "$REPO.err")"
  [ "$got" = "$want" ] || fail "expected stderr '$want', got '$got'"
}

# The hook's Perl programs are files in lib/. A copy of the plugin that lacks a
# readable one must block a commit the whole plugin allows.
if case_start "program files: a copy of the plugin with all of them allows the commit" adopted; then
  plugin_copy "$REPO.plugin"
  stage tests/a.py
  HOOK="$REPO.plugin/hooks/drift-check.sh" run_hook Bash 'git commit -m "Tidy"'
  assert_allow
  case_end
fi

for PROGRAM in parse-command.pl trailer-check.pl req-reader.pl components.pl deny-json.pl; do
  for BROKEN in missing unreadable empty truncated; do
    if case_start "program files: $PROGRAM $BROKEN blocks the commit" adopted; then
      plugin_copy "$REPO.plugin"
      rm "$REPO.plugin/lib/$PROGRAM"
      # A directory in the file's place: it exists, but can't be read.
      [ "$BROKEN" != unreadable ] || mkdir "$REPO.plugin/lib/$PROGRAM"
      [ "$BROKEN" != empty ] || : > "$REPO.plugin/lib/$PROGRAM"
      # Cut off after its header comments: Perl that does nothing and exits 0.
      [ "$BROKEN" != truncated ] || sed -n '/^#/!q;p' "$ROOT/lib/$PROGRAM" > "$REPO.plugin/lib/$PROGRAM"
      stage tests/a.py
      HOOK="$REPO.plugin/hooks/drift-check.sh" run_hook Bash 'git commit -m "Tidy"' 2> "$REPO.err"
      assert_broken_program "$PROGRAM"
      case_end
    fi
  done
done

# A variable of the same name as the one the hook reads a program into, left in
# the environment, must not run in the missing file's place.
for PAIR in PARSE_INPUT=parse-command.pl TRAILER_CHECK=trailer-check.pl REQ_READER=req-reader.pl COMPONENTS=components.pl DENY_JSON=deny-json.pl; do
  PROGRAM="${PAIR#*=}"
  if case_start "program files: $PROGRAM missing blocks the commit though ${PAIR%=*} is inherited" adopted; then
    plugin_copy "$REPO.plugin"
    rm "$REPO.plugin/lib/$PROGRAM"
    stage tests/a.py
    export "${PAIR%=*}=exit 0;"
    HOOK="$REPO.plugin/hooks/drift-check.sh" run_hook Bash 'git commit -m "Tidy"' 2> "$REPO.err"
    unset "${PAIR%=*}"
    assert_broken_program "$PROGRAM"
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

if case_start "smoke: shall: a new requirement with two \"shall\"s is denied, naming the file and ID" adopted; then
  area docs/requirements/auth.md "$ONE"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$ONE" "$TWO"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Add parser requirement"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: rewriting a one-\"shall\" Statement to have two is denied" adopted; then
  area docs/requirements/auth.md "$ONE"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$TWO_RESTATED"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Email on lock"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-001: 2 "shall"s')"
  case_end
fi

if case_start "shall: editing only an attribute of a requirement whose Statement at HEAD has two passes" adopted; then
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

if case_start "shall: moving a two-\"shall\" requirement unchanged to another area file passes" adopted; then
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

if case_start "shall: the count reads the staged blob, not a fix left unstaged" adopted; then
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

if case_start "shall: an amend compares with HEAD's parent, so it can't keep a two-\"shall\" requirement HEAD added" adopted; then
  area docs/requirements/auth.md "$ONE" "$TWO"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "$ONE" "${TWO%approved}implemented"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit --amend -m "Add areas"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: a staged heading req-check can't parse is denied, naming the file" adopted; then
  area docs/requirements/auth.md "$ONE"
  printf '\n### req-aut-003 No colon\n\nThe system shall work.\n\n- Status: approved\n' >> docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Add requirement"'
  assert_deny "Drift check can't count \"shall\"s in the staged area files (req-check: docs/requirements/auth.md:14: cannot parse requirement heading: ### req-aut-003 No colon). Fix the file and stage it again."
  case_end
fi

if case_start "shall: deleting an area file with two-\"shall\" requirements passes" adopted; then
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

if case_start "shall: rewriting a two-\"shall\" Statement to a different two-\"shall\" one is denied" adopted; then
  area docs/requirements/auth.md "$TWO"
  commit_areas docs/requirements/auth.md
  area docs/requirements/auth.md "${TWO/logging/tracing}"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Reword parser requirement"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "shall: the deny message names every finding, in each file" adopted; then
  area docs/requirements/auth.md "$TWO" "$TWO_RESTATED"
  area docs/requirements/parse.md "${TWO/req-aut-002/req-aut-003}"
  git add docs/requirements/auth.md docs/requirements/parse.md
  run_hook Bash 'git commit -m "Add requirements"'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s; docs/requirements/auth.md: req-aut-001: 2 "shall"s; docs/requirements/parse.md: req-aut-003: 2 "shall"s')"
  case_end
fi

if case_start "shall: a NUL byte can't cut a rewritten Statement short to match HEAD's" adopted; then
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
  echo "Drift check: this commit breaks a trace between docs/requirements/ and the tests ($1). Fix each one in this same commit: point the Verification at the test's current path and name, cite a live Requirement ID, put one in a new test's name, or give an implemented requirement a test. No trailer overrides this."
}

if case_start "trace: renaming a test named in an untouched area file's Verification is denied, naming the area file and ID" traced; then
  git mv tests/auth.test.sh tests/login.test.sh
  git diff --cached --quiet -- docs/requirements || fail "the area file should be untouched"
  run_hook Bash 'git commit -m "Rename auth test"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file')"
  case_end
fi

if case_start "trace: deleting a test file named in a Verification is denied" traced; then
  git rm -q tests/auth.test.sh
  if ! git diff --cached --name-only | grep -q tests/auth.test.sh; then fail "the delete should be staged"; fi
  run_hook Bash 'git commit -m "Drop auth test"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file')"
  case_end
fi

if case_start "smoke: trace: a staged test citing a mistyped Requirement ID is denied" traced; then
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks after an hour"'
  run_hook Bash 'git commit -m "Add unlock test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: a staged test citing a retired requirement is denied" traced; then
  write_and_stage tests/lock.test.sh 'test "req-aut-002 still holds"'
  run_hook Bash 'git commit -m "Add old test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-002: retired')"
  case_end
fi

if case_start "trace: marking a requirement implemented with test: TBD is denied" traced; then
  printf '\n### req-aut-003: Unlock\n\nThe system shall unlock the account after an hour.\n\n- Status: implemented\n- Rationale: Users asked.\n- Verification: test: TBD\n' >> docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Unlock done"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-003: implemented with test: TBD')"
  case_end
fi

if case_start "trace: with a broken trace at HEAD, a commit adding none passes and one adding a second is denied, naming only the new one" traced; then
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

if case_start "trace: the check reads the staged blobs, not a fix left unstaged" traced; then
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  printf 'test "req-aut-001 unlocks"\n' > tests/lock.test.sh
  if git diff --quiet; then fail "the working tree should hold the unstaged fix"; fi
  run_hook Bash 'git commit -m "Add unlock test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: a Requirements: unchanged trailer doesn't let a broken trace through" traced; then
  stage src/app.ts
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  run_hook Bash 'git commit -m "Refactor" -m "Requirements: unchanged — pure rename, no behaviour"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: an amend compares with HEAD's parent, so it can't keep a broken trace HEAD added" traced; then
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks"'
  git commit -q -m 'Add unlock test'
  write_and_stage tests/lock.test.sh 'test "req-aut-010 unlocks after an hour"'
  run_hook Bash 'git commit --amend -m "Add unlock test"'
  assert_deny "$(deny_trace 'tests/lock.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: fixing a broken trace HEAD has passes" traced; then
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

if case_start "trace: a Verification listing several tests: editing its requirement passes, adding a mistyped entry is denied with that entry's finding" traced; then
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

if case_start "trace: a commit staging only the requirements README is checked: dropping an Areas row is denied" traced; then
  grep -v '^| aut ' docs/requirements/README.md > README.tmp && mv README.tmp docs/requirements/README.md
  git add docs/requirements/README.md
  if [ "$(git diff --cached --name-only)" != docs/requirements/README.md ]; then fail "only the README should be staged"; fi
  run_hook Bash 'git commit -m "Drop the auth area"'
  assert_deny "$(deny_trace 'tests/auth.test.sh: req-aut-001: undefined')"
  case_end
fi

if case_start "trace: the deny message names every new finding" traced; then
  git mv tests/auth.test.sh tests/login.test.sh
  write_and_stage tests/lock.test.sh 'test "req-aut-010 and req-aut-002"'
  run_hook Bash 'git commit -m "Rework tests"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file; tests/lock.test.sh: req-aut-010: undefined; tests/lock.test.sh: req-aut-002: retired')"
  case_end
fi

if case_start "trace: a trace check error on the staged files is denied with its reason" traced; then
  git rm -q --cached docs/requirements/README.md
  write_and_stage tests/lock.test.sh 'test "req-aut-001 unlocks"'
  if [ ! -f docs/requirements/README.md ]; then fail "the README should stay in the working tree"; fi
  run_hook Bash 'git commit -m "Add unlock test"'
  assert_deny "Drift check can't run the trace check on the staged files (trace-check: no docs/requirements/README.md). Fix the cause and stage it again."
  case_end
fi

# A Verification may name a file no test pattern matches, such as AuthTest.java.
named_test_repo() {
  write_and_stage src/AuthTest.java 'void req_aut_001() {}'
  sed -i 's|^- Verification: .*|- Verification: test: src/AuthTest.java "req_aut_001"|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  git commit -q -m 'Name a Java test'
  git show HEAD:docs/requirements/auth.md | grep -q -F 'src/AuthTest.java' || fail "HEAD's Verification should name src/AuthTest.java"
}

if case_start "trace: removing a test a Verification names is denied, also one no test pattern matches" traced; then
  named_test_repo
  git rm -q src/AuthTest.java
  run_hook Bash "git commit -m \"Drop test\" -m \"$TRAILER\""
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: src/AuthTest.java is not a tracked file')"
  case_end
fi

if case_start "trace: renaming a test a Verification names is denied, also one no test pattern matches" traced; then
  named_test_repo
  git mv src/AuthTest.java src/LoginTest.java
  run_hook Bash "git commit -m \"Rename test\" -m \"$TRAILER\""
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: src/AuthTest.java is not a tracked file')"
  case_end
fi

if case_start "trace: CRLF files and .gitattributes change no finding" traced; then
  printf '* text eol=crlf\n' > .gitattributes
  printf 'test "req-aut-001 locks after 5 failures"\r\ntest "req-aut-010"\r\n' > tests/auth.test.sh
  git -c core.autocrlf=false add .gitattributes tests/auth.test.sh
  run_hook Bash 'git commit -m "CRLF test"'
  assert_deny "$(deny_trace 'tests/auth.test.sh: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: a commit can't hide a Citation with its own .drift-ignore: it is read from HEAD" traced; then
  printf 'src/old.py\n' > docs/requirements/.drift-ignore
  git add docs/requirements/.drift-ignore
  write_and_stage src/old.py '# req-aut-010'
  write_and_stage tests/lock.test.sh 'test "req-aut-001 unlocks"'
  run_hook Bash 'git commit -m "Vendor"'
  assert_deny "$(deny_trace 'src/old.py: req-aut-010: undefined')"
  case_end
fi

if case_start "trace: the commit that installs the workflow applies its own .drift-ignore" seed; then
  write_and_stage vendor/x.py '# req-zzz-001'
  git commit -q -m 'Vendor'
  write_and_stage docs/requirements/README.md '# Requirements'
  run_hook Bash 'git commit -m "Adopt requirements"'
  assert_deny "$(deny_trace 'vendor/x.py: req-zzz-001: undefined')"
  write_and_stage docs/requirements/.drift-ignore 'vendor/'
  run_hook Bash 'git commit -m "Adopt requirements"'
  assert_allow
  case_end
fi

if case_start "trace: a test fixture holding a made-up ID can be committed once .drift-ignore lists it" traced; then
  write_and_stage tests/fixtures/sample.txt 'made-up req-aut-010'
  run_hook Bash 'git commit -m "Add fixture"'
  assert_deny "$(deny_trace 'tests/fixtures/sample.txt: req-aut-010: undefined')"
  git reset -q
  printf 'tests/fixtures/\n' > docs/requirements/.drift-ignore
  git add docs/requirements/.drift-ignore
  git commit -q -m 'Exempt the fixtures'
  git add tests/fixtures/sample.txt
  git diff --cached --quiet && fail "the fixture should be staged"
  run_hook Bash 'git commit -m "Add fixture"'
  assert_allow
  case_end
fi

if case_start "trace: a commit adding a test with no Requirement ID in its name and listing it is denied, and naming it with one passes" traced; then
  write_and_stage tests/lock.test.sh 'test "unlocks"'
  sed -i 's|locks after 5 failures"$|&; tests/lock.test.sh "unlocks"|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Test unlocking"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: new test "unlocks" in tests/lock.test.sh has no live Requirement ID in its name')"
  write_and_stage tests/lock.test.sh 'test "req-aut-001 unlocks"'
  sed -i 's|"unlocks"$|"req-aut-001 unlocks"|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit -m "Test unlocking"'
  assert_allow
  case_end
fi

if case_start "trace: a test with no Requirement ID added on the other branch of a merge passes when the merge is finished" traced; then
  branch_feature
  write_and_stage tests/lock.test.sh 'test "unlocks"'
  sed -i 's|locks after 5 failures"$|&; tests/lock.test.sh "unlocks"|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  leave_feature
  start_merge
  if [ ! -e tests/lock.test.sh ]; then fail "the incoming test should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  # One the resolution adds is new to every parent, so the rule did run.
  write_and_stage tests/more.test.sh 'test "relocks"'
  sed -i 's|"unlocks"$|&; tests/more.test.sh "relocks"|' docs/requirements/auth.md
  git add docs/requirements/auth.md
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: new test "relocks" in tests/more.test.sh has no live Requirement ID in its name')"
  case_end
fi

if case_start "exempt files are left out of the deny message" adopted; then
  stage src/app.ts tests/app.test.ts README.md
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/app.ts')"
  case_end
fi

if case_start "anchored defaults only match at the root: src/docs/ and src/.github/ are checked" adopted; then
  stage src/docs/a.ts src/.github/b.ts
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/.github/b.ts, src/docs/a.ts')"
  case_end
fi

if case_start "manifests are not exempt: package.json and pyproject.toml are checked" adopted; then
  stage package.json pyproject.toml
  run_hook Bash 'git commit -m "Bump deps"'
  assert_deny "$(deny_1 'package.json, pyproject.toml')"
  case_end
fi

if case_start ".drift-ignore patterns exempt more files" adopted; then
  drift_ignore '# Generated' '' 'src/generated/' '*.pb.go' 'vendor/**'
  stage src/generated/api.ts pkg/api.pb.go vendor/lib/a.js
  run_hook Bash 'git commit -m "Regenerate"'
  assert_allow
  case_end
fi

if case_start ".drift-ignore negation re-includes a file its own patterns exempted" adopted; then
  drift_ignore 'vendor/*' '!vendor/patched.js'
  stage vendor/a.js vendor/patched.js
  run_hook Bash 'git commit -m "Patch vendor"'
  assert_deny "$(deny_1 'vendor/patched.js')"
  case_end
fi

if case_start ".drift-ignore can't replace the defaults: a negated default stays exempt" adopted; then
  drift_ignore '!tests/' '!*.md' '!*.lock'
  stage tests/a.py src/notes.md Gemfile.lock
  run_hook Bash 'git commit -m "Tidy"'
  assert_allow
  case_end
fi

if case_start "a missing .drift-ignore means defaults only" adopted; then
  stage tests/a.py src/generated/api.ts
  run_hook Bash 'git commit -m "Regenerate"'
  assert_deny "$(deny_1 'src/generated/api.ts')"
  case_end
fi

if case_start "paths in the conform pending-areas block don't trigger the check" adopted; then
  drift_ignore '# Generated' 'src/generated/' '' '# conform: pending areas' 'src/billing/' 'src/reports/'
  stage src/billing/invoice.ts src/reports/monthly.ts
  run_hook Bash 'git commit -m "Fix invoice"'
  assert_allow
  stage src/auth/login.ts
  run_hook Bash 'git commit -m "Fix invoice and login"'
  assert_deny "$(deny_1 'src/auth/login.ts')"
  case_end
fi

if case_start "the deny message names at most two files, then +N more" adopted; then
  stage src/a.ts src/b.ts src/c.ts src/d.ts src/e.ts tests/a.test.ts
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/a.ts, src/b.ts, +3 more')"
  case_end
fi

if case_start "a commit can't exempt its own files: .drift-ignore is read from HEAD" adopted; then
  printf '*\n' > docs/requirements/.drift-ignore
  git add docs/requirements/.drift-ignore
  stage src/app.ts
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/app.ts')"
  case_end
fi

if case_start "exempt patterns match case-sensitively on every OS" adopted; then
  stage Tests/a.py license.ts src/NOTES.MD
  run_hook Bash 'git commit -m "Add handler"'
  assert_deny "$(deny_1 'Tests/a.py, license.ts, +1 more')"
  case_end
fi

# merge: a commit that finishes a merge of one branch answers only for what the
# resolution wrote, meaning files that match neither the other branch nor git's
# automatic merge.
if case_start "merge: a source change that only the other branch made passes, with no trailer" adopted; then
  branch_feature
  write_and_stage src/app.ts theirs
  leave_feature
  start_merge
  if git diff --cached --quiet -- src/app.ts; then fail "the incoming change should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: a conflict resolved to the other branch's version passes" adopted; then
  conflicted_merge
  write_and_stage src/app.ts theirs
  if git diff --cached --quiet -- src/app.ts; then fail "their version should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

# A file both sides change in separate places: git merges it without a conflict,
# into a version neither side has.
both_change_app() {
  write_and_stage src/app.ts $'one\ntwo\nthree\nfour\nfive'
  commit_side 'Add app'
  branch_feature
  write_and_stage src/app.ts $'ONE\ntwo\nthree\nfour\nfive'
  commit_side 'Change on feature'
  git checkout -q "$MAIN"
  write_and_stage src/app.ts $'one\ntwo\nthree\nfour\nFIVE'
  commit_side 'Change on main'
  start_merge
}

if case_start "merge: git's clean merge of a file both sides changed passes" adopted; then
  both_change_app
  if [ "$(cat src/app.ts)" != $'ONE\ntwo\nthree\nfour\nFIVE' ]; then fail "git should have merged both changes"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: an edit on top of git's clean merge is denied" adopted; then
  both_change_app
  write_and_stage src/app.ts $'ONE\ntwo\nextra\nfour\nFIVE'
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

if case_start "merge: conflict markers staged as git's own merge wrote them are denied" adopted; then
  conflicted_merge
  TREE="$(git merge-tree --write-tree "$(git rev-parse HEAD)" "$(git rev-parse MERGE_HEAD)" | head -n 1)"
  git cat-file blob "$TREE:src/app.ts" > src/app.ts
  git add src/app.ts
  if ! grep -q '^<<<<<<<' src/app.ts; then fail "the staged file should hold conflict markers"; fi
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

if case_start "merge: a source file the resolution adds is denied, though the other branch brought an area file" adopted; then
  branch_feature
  write_and_stage docs/requirements/auth.md '# Auth'
  leave_feature
  start_merge
  write_and_stage src/new.ts added
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/new.ts')"
  case_end
fi

if case_start "merge: an area file changed in the resolution answers for its source changes" adopted; then
  conflicted_merge
  write_and_stage src/app.ts resolved
  write_and_stage docs/requirements/auth.md '# Auth'
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: a deletion the other branch made passes" adopted; then
  write_and_stage src/app.ts base
  commit_side 'Add app'
  branch_feature
  git rm -q src/app.ts
  leave_feature
  start_merge
  if [ -e src/app.ts ]; then fail "the incoming deletion should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: a deletion only the resolution makes is denied" adopted; then
  write_and_stage src/app.ts base
  commit_side 'Add app'
  branch_feature
  write_and_stage src/theirs.ts theirs
  leave_feature
  start_merge
  git rm -q src/app.ts
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

if case_start "merge: a merge=union attribute added in the resolution can't pass a conflict off as git's merge" adopted; then
  conflicted_merge
  write_and_stage .gitattributes 'src/app.ts merge=union'
  write_and_stage src/app.ts $'ours\ntheirs'
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

# Where git can't compute the automatic merge, the ordinary check applies.
if case_start "merge: an octopus merge gets the ordinary check" adopted; then
  MAIN="$(git symbolic-ref --short HEAD)"
  for BRANCH in one two; do
    git checkout -q -b "$BRANCH" "$MAIN"
    write_and_stage "src/$BRANCH.ts" "$BRANCH"
    commit_side "Change on $BRANCH"
  done
  git checkout -q "$MAIN"
  write_and_stage src/main.ts main
  commit_side 'Change on main'
  start_merge one two
  if [ "$(wc -l < .git/MERGE_HEAD)" -ne 2 ]; then fail "two branches should be merging"; fi
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_1 'src/one.ts, src/two.ts')"
  case_end
fi

if case_start "merge: a merge of unrelated histories gets the ordinary check" adopted; then
  MAIN="$(git symbolic-ref --short HEAD)"
  git checkout -q --orphan feature
  git rm -q -rf .
  write_and_stage src/theirs.ts theirs
  commit_side 'Unrelated root'
  git checkout -q "$MAIN"
  start_merge --allow-unrelated-histories feature
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_1 'src/theirs.ts')"
  case_end
fi

if case_start "merge: a two-\"shall\" requirement the other branch already has passes" adopted; then
  branch_feature
  area docs/requirements/auth.md "$TWO"
  git add docs/requirements/auth.md
  leave_feature
  start_merge
  if git diff --cached --quiet -- docs/requirements; then fail "the incoming area file should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: a two-\"shall\" requirement the resolution writes is denied" adopted; then
  conflicted_merge
  write_and_stage src/app.ts theirs
  area docs/requirements/auth.md "$TWO"
  git add docs/requirements/auth.md
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_shall 'docs/requirements/auth.md: req-aut-002: 2 "shall"s')"
  case_end
fi

if case_start "merge: a broken trace the other branch already has passes" traced; then
  branch_feature
  git mv tests/auth.test.sh tests/login.test.sh
  leave_feature
  start_merge
  if [ -e tests/auth.test.sh ]; then fail "the incoming rename should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: a trace the resolution breaks is denied" traced; then
  branch_feature
  write_and_stage src/theirs.ts theirs
  leave_feature
  start_merge
  git mv tests/auth.test.sh tests/login.test.sh
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file')"
  case_end
fi

# A clean merge of "feature", which alone changes src/app.ts.
incoming_app() {
  write_and_stage src/app.ts base
  commit_side 'Add app'
  branch_feature
  write_and_stage src/app.ts theirs
  leave_feature
  start_merge
}

if case_start "merge: putting back our version over the other branch's change is denied" adopted; then
  incoming_app
  git checkout -q HEAD -- src/app.ts
  if ! git diff --cached --quiet -- src/app.ts; then fail "our version should be staged"; fi
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  run_hook Bash "git commit -m Merge -m \"$TRAILER\""
  assert_allow
  case_end
fi

if case_start "merge: a conflict resolved wholly to our version is denied" adopted; then
  conflicted_merge
  git checkout -q HEAD -- src/app.ts
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

# The same fixture in a SHA-256 repository.
sha256_repo() {
  rm -rf .git seed.txt docs tests
  git init -q --object-format=sha256
  git config user.email test@example.com
  git config user.name Test
  git config commit.gpgsign false
  git config core.autocrlf false
  echo seed > seed.txt
  git add seed.txt
  git commit -q -m seed
}

if case_start "merge: a SHA-256 repository gets the same check" adopted; then
  sha256_repo
  adopt
  conflicted_merge
  write_and_stage src/app.ts theirs
  run_hook Bash 'git commit --no-edit'
  assert_allow
  write_and_stage src/app.ts resolved
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

if case_start "a SHA-256 repository gets the trace check" adopted; then
  sha256_repo
  adopt
  trace_repo
  git mv tests/auth.test.sh tests/login.test.sh
  run_hook Bash 'git commit -m "Rename test"'
  assert_deny "$(deny_trace 'docs/requirements/auth.md: req-aut-001: tests/auth.test.sh is not a tracked file')"
  case_end
fi

# An error while working out the merge must not fall back to the looser
# ordinary check: here that check would pass, on the other branch's area file.
for FAILURE in 'exit 128' 'exit 1' 'exit 0'; do
  if case_start "merge: a merge-tree that ends with \`$FAILURE\` and no tree fails the hook" adopted; then
    branch_feature
    write_and_stage docs/requirements/auth.md '# Auth'
    leave_feature
    start_merge
    write_and_stage src/new.ts added
    run_hook_with_git "case \" \$* \" in *' merge-tree '*) $FAILURE ;; esac" 'git commit --no-edit'
    assert_failed
    case_end
  fi
done

for BROKEN in merge-base write-tree version; do
  if case_start "merge: a failing \`git $BROKEN\` fails the hook" adopted; then
    incoming_app
    run_hook_with_git "case \" \$* \" in *' $BROKEN '*) exit 128 ;; esac" 'git commit --no-edit'
    assert_failed
    case_end
  fi
done

# git before 2.38 has no `merge-tree --write-tree`.
OLD_GIT='case " $* " in
  *" version "*) echo "git version 2.37.1"; exit 0 ;;
  *" merge-tree "*) exit 129 ;;
esac'

if case_start "merge: a git without \`merge-tree --write-tree\` gets the ordinary check" adopted; then
  incoming_app
  run_hook_with_git "$OLD_GIT" 'git commit --no-edit'
  assert_deny "$(deny_1 'src/app.ts')"
  case_end
fi

# Under the ordinary check, findings another parent already has still don't count.
if case_start "merge: the ordinary check ignores a two-\"shall\" requirement the other branch has" adopted; then
  branch_feature
  area docs/requirements/auth.md "$TWO"
  git add docs/requirements/auth.md
  leave_feature
  start_merge
  run_hook_with_git "$OLD_GIT" 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: the ordinary check ignores a broken trace the other branch has" traced; then
  branch_feature
  git mv tests/auth.test.sh tests/login.test.sh
  leave_feature
  start_merge
  run_hook_with_git "$OLD_GIT" 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: an octopus merge's parents' \"shall\" findings don't count" adopted; then
  MAIN="$(git symbolic-ref --short HEAD)"
  git checkout -q -b one
  write_and_stage src/one.ts one
  commit_side 'Change on one'
  git checkout -q -b two "$MAIN"
  area docs/requirements/auth.md "$TWO"
  git add docs/requirements/auth.md
  commit_side 'Change on two'
  git checkout -q "$MAIN"
  write_and_stage src/main.ts main
  commit_side 'Change on main'
  start_merge one two
  if [ "$(wc -l < .git/MERGE_HEAD)" -ne 2 ]; then fail "two branches should be merging"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

# "feature" adds an area file holding active req-aut-004, then merges cleanly;
# the resolution adds a source file.
incoming_requirement() {
  branch_feature
  write_and_stage docs/requirements/README.md "$(auth_table)"
  write_and_stage docs/requirements/auth.md $'# Auth\n\n### req-aut-004: Lock'
  leave_feature
  start_merge
  write_and_stage src/new.ts added
}

RESTORED='git commit -m Merge -m "Requirements: restored — req-aut-004"'
DENY_NOT_ACTIVE='The restored trailer names req-aut-004, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'

if case_start "merge: restored may name a requirement only the other branch had" adopted; then
  incoming_requirement
  run_hook Bash "$RESTORED"
  assert_allow
  case_end
fi

if case_start "merge: restored can't name a requirement the merge result retires" restored; then
  branch_feature
  write_and_stage src/theirs.ts theirs
  leave_feature
  write_and_stage docs/requirements/auth.md $'# Auth\n\n### ~~req-aut-004~~: Lock (retired)'
  commit_side 'Retire on main'
  git checkout -q feature
  start_merge "$MAIN"
  write_and_stage src/new.ts added
  run_hook Bash "$RESTORED"
  assert_deny "$DENY_NOT_ACTIVE"
  case_end
fi

if case_start "merge: restored can't name a requirement the merge result retires by status" restored; then
  branch_feature
  write_and_stage src/theirs.ts theirs
  leave_feature
  write_and_stage docs/requirements/auth.md $'# Auth\n\n### req-aut-004: Lock\n\n- Status: retired'
  commit_side 'Retire on main'
  git checkout -q feature
  start_merge "$MAIN"
  write_and_stage src/new.ts added
  run_hook Bash "$RESTORED"
  assert_deny "$DENY_NOT_ACTIVE"
  case_end
fi

# main commits an area file that can't be parsed before "feature" branches off;
# "feature" fixes it, so the merge stages the fix while HEAD still holds the
# broken one. $1 is what the fixed file holds.
incoming_fix() {
  write_and_stage docs/requirements/auth.md $'# Auth\n\n### req-aut-004 No colon'
  commit_side 'Break the heading'
  branch_feature
  write_and_stage docs/requirements/auth.md "$1"
  leave_feature
  git merge -q --no-ff --no-commit feature >/dev/null 2>&1 || fail "the merge should be clean"
  write_and_stage src/new.ts added
}

if case_start "merge: restored tries the other parent when HEAD's area file can't be parsed" restored; then
  incoming_fix $'# Auth\n\n### req-aut-004: Lock'
  run_hook Bash "$RESTORED"
  assert_allow
  case_end
fi

if case_start "merge: restored gives HEAD's parse error when no other parent holds the ID" restored; then
  incoming_fix $'# Auth\n\n### req-aut-005: Other'
  run_hook Bash "$RESTORED"
  assert_deny "Drift check can't look up req-aut-004, which the restored trailer names: its area file at HEAD can't be parsed (docs/requirements/auth.md:3: cannot parse requirement heading: ### req-aut-004 No colon). Abort the merge (git merge --abort), fix that file, commit the fix, then merge again."
  case_end
fi

# The resolution keeps HEAD's broken file, so only the other parent can be read.
if case_start "merge: restored gives the staged files' parse error, to be fixed in the merge" restored; then
  incoming_fix $'# Auth\n\n### req-aut-004: Lock'
  git checkout -q HEAD -- docs/requirements/auth.md
  run_hook Bash "$RESTORED"
  assert_deny "Drift check can't look up req-aut-004, which the restored trailer names: its area file in the staged files can't be parsed (docs/requirements/auth.md:3: cannot parse requirement heading: ### req-aut-004 No colon). Fix that file, stage it with git add, then make this commit."
  write_and_stage docs/requirements/auth.md $'# Auth\n\n### req-aut-004: Lock'
  run_hook Bash "$RESTORED"
  assert_allow
  case_end
fi

# The other parent's file is broken and the resolution keeps HEAD's, which
# doesn't have the ID.
if case_start "merge: restored gives the other parent's parse error, naming its commit" restored; then
  branch_feature
  write_and_stage docs/requirements/auth.md $'# Auth\n\n### req-aut-005 No colon'
  leave_feature
  git merge -q --no-ff --no-commit feature >/dev/null 2>&1 || fail "the merge should be clean"
  git checkout -q HEAD -- docs/requirements/auth.md
  write_and_stage src/new.ts added
  THEIRS="$(git rev-parse feature)"
  run_hook Bash 'git commit -m Merge -m "Requirements: restored — req-aut-005"'
  assert_deny "Drift check can't look up req-aut-005, which the restored trailer names: its area file in the merged commit ${THEIRS:0:7} can't be parsed (docs/requirements/auth.md:3: cannot parse requirement heading: ### req-aut-005 No colon). Abort the merge (git merge --abort), fix that file on the branch being merged, commit the fix, then merge again."
  case_end
fi

# Both sides append to the same line range, which only a merge driver settles.
both_append() {
  write_and_stage .gitattributes "src/app.ts merge=$1"
  write_and_stage src/app.ts base
  commit_side 'Add app'
  branch_feature
  write_and_stage src/app.ts $'base\ntheirs'
  leave_feature
  write_and_stage src/app.ts $'base\nours'
  commit_side 'Append on main'
}

if case_start "merge: a file merged by a built-in driver that HEAD's attributes name passes" adopted; then
  both_append union
  start_merge
  if [ "$(cat src/app.ts)" != $'base\nours\ntheirs' ]; then fail "git should have merged by union"; fi
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "merge: a custom merge driver's result is denied" adopted; then
  git config merge.mine.driver 'echo driven > %A'
  both_append mine
  start_merge
  if [ "$(cat src/app.ts)" != driven ]; then fail "the driver should have written the file"; fi
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_merge 'src/app.ts')"
  case_end
fi

# --- Areas own source paths --------------------------------------------------

# The deny for Areas that haven't answered, from the words for what changes the
# source and "<code> <area-file> <files>" arguments.
deny_areas_for() {
  local subject="$1" code file files list=""
  shift
  while [ $# -gt 0 ]; do
    read -r code file files <<< "$1"
    [ -z "$list" ] || list+="; "
    list+="$code ($files) needs docs/requirements/$file"
    shift
  done
  echo "Drift check: $subject source files of Areas that haven't answered: $list. Update the affected requirement in each of those files in this same commit, or, if the Area's observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged (xxx) — <reason>\", one for each Area (without \"(xxx)\" it covers every Area); if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
}
deny_areas() { deny_areas_for 'this commit changes' "$@"; }
MERGE_CHANGES="this merge's resolution changes"
# The commit command with each argument as a trailer.
with_trailers() {
  local command='git commit -m "Change"' trailers="" line
  for line in "$@"; do trailers+="$line"$'\n'; done
  [ -z "$trailers" ] || command+=" -m \"${trailers%$'\n'}\""
  printf '%s' "$command"
}
UNCHANGED_AUT='Requirements: unchanged (aut) — pure rename, no behaviour'
UNCHANGED_BIL='Requirements: unchanged (bil) — pure rename, no behaviour'
DENY_AUT="$(deny_areas 'aut auth.md src/auth/lock.ts')"

if case_start "smoke: owner: another Area's file doesn't answer" owned; then
  stage src/auth/lock.ts docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_AUT"
  case_end
fi

if case_start "owner: the Area's own file answers" owned; then
  stage src/auth/lock.ts docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "owner: a trailer naming the Area, or naming none, answers; one naming another doesn't" owned; then
  stage src/auth/lock.ts
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_allow
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  run_hook Bash "$(with_trailers "$UNCHANGED_BIL")"
  assert_deny "$DENY_AUT"
  run_hook Bash 'git commit -m "Change" --trailer "Requirements: unchanged (aut) — pure rename, no behaviour"'
  assert_allow
  case_end
fi

if case_start "owner: a named trailer needs a reason of three words and a lower-case code" owned; then
  stage src/auth/lock.ts
  run_hook Bash "$(with_trailers 'Requirements: unchanged (aut) — renamed')"
  assert_deny "$DENY_TRAILER"
  run_hook Bash "$(with_trailers 'Requirements: unchanged (AUT) — pure rename, no behaviour')"
  assert_deny "$DENY_TRAILER"
  case_end
fi

if case_start "owner: several Areas are denied until each has answered" owned; then
  stage src/auth/lock.ts src/billing/charge.ts
  BOTH="$(deny_areas 'aut auth.md src/auth/lock.ts' 'bil billing.md src/billing/charge.ts')"
  run_hook Bash "$(with_trailers)"
  assert_deny "$BOTH"
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_deny "$(deny_areas 'bil billing.md src/billing/charge.ts')"
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT" "$UNCHANGED_BIL")"
  assert_allow
  stage docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'bil billing.md src/billing/charge.ts')"
  run_hook Bash "$(with_trailers "$UNCHANGED_BIL")"
  assert_allow
  stage docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "owner: trailers split over closing paragraphs count together" owned; then
  stage src/auth/lock.ts src/billing/charge.ts
  run_hook Bash "git commit -m 'Change' -m '$UNCHANGED_AUT' -m '$UNCHANGED_BIL' -m 'Co-Authored-By: A <a@example.com>'"
  assert_allow
  run_hook Bash "git commit -m 'Change' -m '$UNCHANGED_AUT' -m 'Some closing prose.' -m '$UNCHANGED_BIL'"
  assert_deny "$(deny_areas 'aut auth.md src/auth/lock.ts')"
  case_end
fi

if case_start "owner: the message names two of an Area's files and counts the rest" owned; then
  stage src/auth/a.ts src/auth/b.ts src/auth/c.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'aut auth.md src/auth/a.ts, src/auth/b.ts, +1 more')"
  case_end
fi

if case_start "owner: restored answers only for the Area of its requirement" owned; then
  stage src/auth/lock.ts
  run_hook Bash "$(with_trailers 'Requirements: restored — req-aut-004')"
  assert_allow
  run_hook Bash "$(with_trailers 'Requirements: restored — req-bil-001')"
  assert_deny "$DENY_AUT"
  stage src/billing/charge.ts
  run_hook Bash "$(with_trailers 'Requirements: restored — req-bil-001' "$UNCHANGED_AUT")"
  assert_allow
  run_hook Bash "$(with_trailers 'Requirements: restored — req-bil-009' "$UNCHANGED_AUT")"
  assert_deny 'The restored trailer names req-bil-009, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
  case_end
fi

if case_start "owner: restored can't name a requirement or an Area that the same commit adds" owned; then
  printf '\n### req-aut-009: New\n' >> docs/requirements/auth.md
  git add docs/requirements/auth.md
  stage src/billing/charge.ts
  run_hook Bash "$(with_trailers 'Requirements: restored — req-aut-009')"
  assert_deny 'The restored trailer names req-aut-009, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
  git reset -q --hard
  area_table "$AUT" "$BIL" 'crm crm.md /src/crm/' > docs/requirements/README.md
  printf '# CRM\n\n## Requirements\n\n### req-crm-001: Contact\n' > docs/requirements/crm.md
  git add docs/requirements
  stage src/auth/lock.ts
  run_hook Bash "$(with_trailers 'Requirements: restored — req-crm-001')"
  assert_deny 'The restored trailer names req-crm-001, which is not an active requirement in docs/requirements/. Name the requirement the fix restores.'
  case_end
fi

if case_start "owner: an unclaimed file is answered by any area file or trailer" owned; then
  stage src/main.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_1 'src/main.ts')"
  run_hook Bash "$(with_trailers "$UNCHANGED_BIL")"
  assert_allow
  run_hook Bash "$(with_trailers 'Requirements: restored — req-bil-001')"
  assert_allow
  stage docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "owner: exempt files stay exempt whatever claims them" owned; then
  drift_ignore '/src/auth/generated/'
  stage src/auth/lock.test.ts src/auth/notes.md src/auth/generated/client.ts src/auth/lock.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_AUT"
  git reset -q src/auth/lock.ts
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "owner: patterns are comma-separated, anchored at the root and may be backticked" owned; then
  area_table 'aut auth.md `/src/auth/`, `bin/run.sh` , *.sql' "$BIL" > docs/requirements/README.md
  git add docs/requirements/README.md
  git commit -q -m 'Widen aut'
  stage bin/run.sh schema.sql
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'aut auth.md bin/run.sh, schema.sql')"
  git reset -q
  stage tools/bin/run.sh db/schema.sql
  run_hook Bash "$(with_trailers "$UNCHANGED_BIL")"
  assert_allow
  case_end
fi

if case_start "owner: an existing file is judged by the table at HEAD" owned; then
  area_table 'aut auth.md /src/login/' 'bil billing.md /src/billing/, /src/auth/' > docs/requirements/README.md
  git add docs/requirements/README.md
  stage src/auth/lock.ts docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_AUT"
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_allow
  case_end
fi

if case_start "owner: a new path is judged by the staged table" owned; then
  area_table "$AUT" "$BIL" 'exp export.md /src/export/' > docs/requirements/README.md
  git add docs/requirements/README.md
  stage src/export/csv.ts docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'exp export.md src/export/csv.ts')"
  stage docs/requirements/export.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "owner: an unstaged table change claims nothing" owned; then
  area_table "$AUT" "$BIL" 'exp export.md /src/export/' > docs/requirements/README.md
  stage src/export/csv.ts docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  git add docs/requirements/README.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'exp export.md src/export/csv.ts')"
  case_end
fi

if case_start "owner: an amend is judged by the table at HEAD's parent" owned; then
  stage src/auth/lock.ts docs/requirements/auth.md
  git commit -q -m 'Change lock'
  git reset -q HEAD~1 -- docs/requirements/auth.md
  stage docs/requirements/billing.md
  run_hook Bash 'git commit --amend -m "Change lock"'
  assert_deny "$DENY_AUT"
  case_end
fi

if case_start "owner: the commit that installs the table claims only its new files" adopted; then
  write_and_stage src/auth/old.ts old
  commit_side 'Add source'
  area_table "$AUT" > docs/requirements/README.md
  git add docs/requirements/README.md
  stage src/auth/old.ts docs/requirements/other.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  stage src/auth/new.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'aut auth.md src/auth/new.ts')"
  case_end
fi

if case_start "owner: an Area with no paths, or a table with no paths column, behaves as before" owned; then
  area_table 'aut auth.md' "$BIL" > docs/requirements/README.md
  git add docs/requirements/README.md
  git commit -q -m 'Drop the paths of aut'
  stage src/auth/lock.ts docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  git reset -q
  printf '# Requirements\n\n## Areas\n\n| Code | Area | File | Scope |\n|---|---|---|---|\n| bil | Billing | billing.md | /src/billing/ |\n' > docs/requirements/README.md
  git add docs/requirements/README.md
  git commit -q -m 'Drop the column'
  stage src/billing/charge.ts docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "owner: the Area table is found below another table in the section" owned; then
  perl -pi -e 's/^## Areas$/## Areas\n\n| Term | Meaning |\n|---|---|\n| Area | A part of the system. |/' docs/requirements/README.md
  if ! grep -q '| Term |' docs/requirements/README.md; then fail "the legend table should be in the README"; fi
  git add docs/requirements/README.md
  git commit -q -m 'Add a legend'
  stage src/auth/lock.ts docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_AUT"
  case_end
fi

if case_start "owner: a CRLF table and a linked area file are read" owned; then
  area_table 'aut [auth](./auth.md) /src/auth/' | sed 's/$/\r/' > docs/requirements/README.md
  git add docs/requirements/README.md
  git commit -q -m 'CRLF table'
  stage src/auth/lock.ts docs/requirements/billing.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_AUT"
  case_end
fi

if case_start "owner: a failure reading the table at HEAD fails the hook" owned; then
  stage src/auth/lock.ts docs/requirements/billing.md
  run_hook_with_git 'case " $* " in *" cat-file --batch "*) exit 128 ;; esac' "$(with_trailers)"
  assert_failed
  case_end
fi

if case_start "owner: a merge resolution is held to the Area of what it wrote" owned; then
  branch_feature
  write_and_stage src/auth/lock.ts theirs
  commit_side 'Change on feature'
  git checkout -q "$MAIN"
  write_and_stage src/auth/lock.ts ours
  commit_side 'Change on main'
  start_merge
  write_and_stage src/auth/lock.ts resolved
  write_and_stage docs/requirements/billing.md '# Billing'
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_areas_for "$MERGE_CHANGES" 'aut auth.md src/auth/lock.ts')"
  write_and_stage docs/requirements/auth.md '# Auth'
  run_hook Bash 'git commit --no-edit'
  assert_allow
  case_end
fi

if case_start "owner: a resolution edit to a file the other branch added is judged by the staged table" owned; then
  branch_feature
  area_table "$AUT" "$BIL" 'exp export.md /src/export/' > docs/requirements/README.md
  git add docs/requirements/README.md
  write_and_stage src/export/csv.ts theirs
  leave_feature
  start_merge
  write_and_stage src/export/csv.ts resolved
  write_and_stage docs/requirements/auth.md '# Auth'
  run_hook Bash 'git commit --no-edit'
  assert_deny "$(deny_areas_for "$MERGE_CHANGES" 'exp export.md src/export/csv.ts')"
  case_end
fi

# The deny for stale Area paths, from the findings joined as given, and the
# words for what leaves them.
deny_stale() {
  echo "Drift check: ${2:-this commit leaves} Area paths stale: $1. Update the Paths column of the Area table in docs/requirements/README.md in this same commit: change or drop a path that matches no file, and add a moved file's new path to an Area. No trailer overrides this."
}
MERGE_LEAVES="this merge's resolution leaves"
NO_AUT="aut's path /src/auth/ matches no file"
MOVED_LOCK='src/auth/lock.ts (aut) moved to lib/lock.ts, which no Area claims'

# A second file for aut, so that moving or deleting one leaves its path matched.
second_auth_file() {
  write_and_stage src/auth/token.ts 'token one
token two
token three'
  commit_side 'Add token'
}
move() {
  mkdir -p "$(dirname "$2")"
  git mv "$1" "$2"
}
# The staged table with aut's paths cell set to $1, and bil as it was.
stage_aut_paths() {
  area_table "aut auth.md $1" "$BIL" > docs/requirements/README.md
  git add docs/requirements/README.md
}

if case_start "smoke: stale: removing the last file an Area path matches is denied until the table is updated" owned; then
  git rm -q src/auth/lock.ts
  stage docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_stale "$NO_AUT")"
  run_hook Bash "$(with_trailers "$TRAILER" "$UNCHANGED_AUT")"
  assert_deny "$(deny_stale "$NO_AUT")"
  run_hook Bash "$(with_trailers 'Requirements: restored — req-aut-004')"
  assert_deny "$(deny_stale "$NO_AUT")"
  stage_aut_paths ''
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "stale: a path that keeps a file is not a finding" owned; then
  second_auth_file
  git rm -q src/auth/lock.ts
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_allow
  git rm -q src/auth/token.ts
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_deny "$(deny_stale "$NO_AUT")"
  case_end
fi

if case_start "stale: each emptied path is named, and one that already matched nothing is not" owned; then
  stage_aut_paths '/src/auth/, /src/gone/, /bin/run.sh'
  write_and_stage bin/run.sh run
  commit_side 'Widen aut'
  git rm -q bin/run.sh
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "aut's path /bin/run.sh matches no file")"
  git rm -q src/billing/charge.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "aut's path /bin/run.sh matches no file; bil's path /src/billing/ matches no file")"
  case_end
fi

if case_start "smoke: stale: moving a file to an unclaimed path is denied until the table claims it" owned; then
  second_auth_file
  move src/auth/lock.ts lib/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "$MOVED_LOCK")"
  stage docs/requirements/auth.md
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_deny "$(deny_stale "$MOVED_LOCK")"
  stage_aut_paths '/src/auth/, /lib/lock.ts'
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "stale: moving a whole Area folder names the emptied path and each move" owned; then
  second_auth_file
  move src/auth lib
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "$NO_AUT; $MOVED_LOCK; src/auth/token.ts (aut) moved to lib/token.ts, which no Area claims")"
  stage_aut_paths '/lib/'
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  case_end
fi

if case_start "stale: the message names two moved files and counts the rest" owned; then
  second_auth_file
  write_and_stage src/auth/a.ts 'only a'
  write_and_stage src/auth/b.ts 'only b'
  commit_side 'Add more'
  for f in a b lock; do move "src/auth/$f.ts" "lib/$f.ts"; done
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale 'src/auth/a.ts (aut) moved to lib/a.ts, which no Area claims; src/auth/b.ts (aut) moved to lib/b.ts, which no Area claims; +1 more moved')"
  case_end
fi

if case_start "stale: a move into another Area's path, or to an exempt path, is not a finding" owned; then
  second_auth_file
  move src/auth/lock.ts src/billing/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  git reset -q --hard
  move src/auth/lock.ts docs/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  git reset -q --hard
  move src/auth/lock.ts lib/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "$MOVED_LOCK")"
  case_end
fi

if case_start "stale: rename settings in the repo's config don't hide a move" owned; then
  second_auth_file
  git config diff.renames false
  git config diff.renameLimit 1
  move src/auth/lock.ts lib/lock.ts
  move src/billing/charge.ts lib/charge.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "bil's path /src/billing/ matches no file; src/billing/charge.ts (bil) moved to lib/charge.ts, which no Area claims; $MOVED_LOCK")"
  case_end
fi

if case_start "stale: an empty file deleted beside an empty one added is not a move" owned; then
  second_auth_file
  : > src/auth/__init__.py
  git add src/auth/__init__.py
  commit_side 'Add package file'
  git rm -q src/auth/__init__.py
  mkdir -p lib
  : > lib/__init__.py
  git add lib/__init__.py
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  move src/auth/lock.ts lib/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "$MOVED_LOCK")"
  case_end
fi

if case_start "stale: a path left matching only files its cell negates is stale" owned; then
  stage_aut_paths '/src/auth/*, !/src/auth/gen.py'
  write_and_stage src/auth/gen.py gen
  commit_side 'Add generated file'
  git rm -q src/auth/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale "aut's path /src/auth/* matches no file")"
  case_end
fi

if case_start "stale: an amend that empties a path is denied" owned; then
  stage docs/requirements/auth.md
  commit_side 'Edit auth'
  git rm -q src/auth/lock.ts
  run_hook Bash "git commit --amend -m \"Edit auth\" -m \"$TRAILER\""
  assert_deny "$(deny_stale "$NO_AUT")"
  case_end
fi

if case_start "stale: a merge resolution is held to what it removed or moved, not what the other branch did" owned; then
  second_auth_file
  branch_feature
  git rm -q src/billing/charge.ts
  leave_feature
  start_merge
  run_hook Bash "git commit -m Merge -m \"$TRAILER\""
  assert_allow
  move src/auth/lock.ts lib/lock.ts
  run_hook Bash "git commit -m Merge -m \"$TRAILER\""
  assert_deny "$(deny_stale "$MOVED_LOCK" "$MERGE_LEAVES")"
  git rm -q -f src/auth/token.ts
  run_hook Bash "git commit -m Merge -m \"$TRAILER\""
  assert_deny "$(deny_stale "$NO_AUT; $MOVED_LOCK" "$MERGE_LEAVES")"
  case_end
fi

if case_start "stale: a resolution move of a file the other branch added is denied" owned; then
  branch_feature
  write_and_stage src/auth/new.ts 'only new'
  leave_feature
  start_merge
  move src/auth/new.ts lib/new.ts
  run_hook Bash "git commit -m Merge -m \"$TRAILER\""
  assert_deny "$(deny_stale 'src/auth/new.ts (aut) moved to lib/new.ts, which no Area claims' "$MERGE_LEAVES")"
  case_end
fi

if case_start "hooks.json registers the hook for Bash|PowerShell and blocks on failure"; then
  HOOK_ENTRY="$(perl -MJSON::PP -e '
    local $/; open my $f, "<", $ARGV[0] or die; my $j = decode_json(<$f>);
    for my $m (@{ $j->{hooks}{PreToolUse} || [] }) {
      for my $h (@{ $m->{hooks} || [] }) {
        next unless ($h->{command} // "") =~ /drift-check\.sh/;
        print join "|", $m->{matcher}, $h->{type}, $h->{onFailure} // "", $h->{timeout} // "";
      }
    }
  ' "$HOOKS_JSON")"
  # A timeout blocks the commit too, so it leaves room for a machine at full load.
  if [ "$HOOK_ENTRY" != "Bash|PowerShell|command|block|120" ]; then
    fail "expected matcher Bash|PowerShell, type command, onFailure block, timeout 120; got: $HOOK_ENTRY"
  fi
  case_end
fi

if case_start "no git hook is installed: human commits are untouched" adopted; then
  stage src/app.ts
  run_hook Bash 'git commit -m "Add app"'
  INSTALLED="$(find .git/hooks -type f ! -name '*.sample' 2>/dev/null)"
  if [ -n "$INSTALLED" ]; then fail "unexpected git hooks: $INSTALLED"; fi
  if ! git commit -q -m "Human commit"; then fail "a plain human git commit should succeed"; fi
  case_end
fi

if case_start "fixture: a copy lacking a tracked file the fixture has still names only the staged source file" adopted; then
  rm seed.txt
  stage src/app.ts
  if ! git diff --name-only | grep -q -x seed.txt; then fail "the copy should show seed.txt as an unstaged delete"; fi
  run_hook Bash 'git commit -m "Add app"'
  assert_deny "$(deny_1 'src/app.ts')"
  case_end
fi

# --- Component Requirements --------------------------------------------------

# deny_areas for a commit whose Areas sit in app/: "<code> <area-file> <files>".
deny_app_areas() {
  local message
  message="$(deny_areas "$@")"
  echo "${message//needs docs\//needs app/docs/}"
}
DENY_WEB="$(deny_app_areas 'web web.md app/src/web.ts')"

if case_start "component: a Component's source needs its own Area's file" mono; then
  stage app/src/web.ts docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_WEB"
  stage app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

WEB_README=app/docs/requirements/README.md

# web_table <paths>: rewrite and stage app's Area table.
web_table() {
  area_table "web web.md $1" > "$WEB_README"
  git add "$WEB_README"
}

deny_stale_in() {
  local message
  message="$(deny_stale "$2")"
  echo "${message/docs\/requirements\/README.md/$1}"
}

deny_table() {
  echo "Drift check can't read a Component's Area table ($1). Fix that file and stage it again."
}

deny_not_active() {
  echo "The restored trailer names $1, which is not an active requirement in docs/requirements/. Name the requirement the fix restores."
}

if case_start "component: an Area claims nothing outside its own folder" mono; then
  # app's /src/ is app/src/, not the root's src/.
  stage src/auth/lock.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_AUT"
  # And a root path can't reach into the Component.
  git rm -q --cached src/auth/lock.ts
  git checkout -q HEAD -- src/auth/lock.ts
  stage_aut_paths '/src/auth/, /app/src/'
  git commit -q -m 'Aim aut at app'
  stage app/src/web.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_WEB"
  case_end
fi

if case_start "component: a file belongs to its nearest Component with a README" mono; then
  write_and_stage app/src/inner/.scratch/f/issues/01-a.md ticket
  write_and_stage app/src/inner/src/deep.ts deep
  commit_side 'A Component with no Requirements'
  stage app/src/inner/src/deep.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_app_areas 'web web.md app/src/inner/src/deep.ts')"
  component app/src/inner inr
  git commit -q -m 'Give inner its own Requirements'
  stage app/src/inner/src/deep.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas_for 'this commit changes' 'inr inr.md app/src/inner/src/deep.ts' |
    sed 's|needs docs/|needs app/src/inner/docs/|')"
  case_end
fi

if case_start "component: each Area a commit touches answers, across Components" mono; then
  component lib/core cor
  git commit -q -m 'Add a second Component'
  stage src/auth/lock.ts app/src/web.ts lib/core/src/cor.ts app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  expected="$(deny_areas 'aut auth.md src/auth/lock.ts' 'cor cor.md lib/core/src/cor.ts')"
  assert_deny "${expected/needs docs\/requirements\/cor.md/needs lib\/core\/docs\/requirements\/cor.md}"
  run_hook Bash "$(with_trailers 'Requirements: unchanged (cor) — pure rename, no behaviour' "$UNCHANGED_AUT")"
  assert_allow
  case_end
fi

if case_start "component: the root's own Areas own code outside every Component" mono; then
  write_and_stage tools/build.sh build
  stage_aut_paths '/src/auth/, /tools/'
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'aut auth.md tools/build.sh')"
  case_end
fi

if case_start "component: a commit from inside a Component gets the same answer" mono; then
  stage app/src/web.ts
  cd app || exit 1
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_WEB"
  case_end
fi

if case_start "component: a README under installed dependencies declares nothing" mono; then
  component node_modules/dep web
  stage app/src/web.ts app/docs/requirements/web.md
  run_hook Bash "$(with_trailers 'Requirements: unchanged — vendored copy only')"
  assert_allow
  case_end
fi

if case_start "component: stale: emptying a Component's path is denied, naming its README" mono; then
  write_and_stage app/lib/a.ts a
  commit_side 'Another app file'
  git rm -q app/src/web.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale_in "$WEB_README" "web's path /src/ matches no file")"
  git rm -q src/auth/lock.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  expected="$(deny_stale "$NO_AUT; web's path /src/ matches no file")"
  assert_deny "${expected/in docs\/requirements\/README.md/in docs\/requirements\/README.md and $WEB_README}"
  case_end
fi

if case_start "component: stale: moving a file out of a Component's Area to an unclaimed path is denied" mono; then
  write_and_stage app/src/other.ts other
  commit_side 'Another app file'
  move app/src/web.ts tools/web.ts
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_stale_in "$WEB_README" 'app/src/web.ts (web) moved to tools/web.ts, which no Area claims')"
  stage_aut_paths '/src/auth/, /tools/'
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  case_end
fi

if case_start "component: stale: moving a whole Component leaves its paths as they were" mono; then
  git mv app service
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  case_end
fi

if case_start "component: a restored trailer finds its requirement in any Component" mono; then
  stage app/src/web.ts
  run_hook Bash "$(with_trailers 'Requirements: restored — req-web-001')"
  assert_allow
  run_hook Bash "$(with_trailers 'Requirements: restored — req-web-002')"
  assert_deny "$(deny_not_active req-web-002)"
  run_hook Bash "$(with_trailers 'Requirements: unchanged (web) — pure rename, no behaviour')"
  assert_allow
  case_end
fi

if case_start "component: an Area code used in two tables denies, naming both" mono; then
  component lib/core web
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "Drift check: Area code web is used in two Area tables ($WEB_README and lib/core/docs/requirements/README.md). Area codes are unique across the repo: give one of the Areas another code in this same commit."
  git rm -q -r -f lib
  component lib/core aut
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "Drift check: Area code aut is used in two Area tables (docs/requirements/README.md and lib/core/docs/requirements/README.md). Area codes are unique across the repo: give one of the Areas another code in this same commit."
  case_end
fi

if case_start "component: the shall count covers a Component's area file" mono; then
  printf '# Web\n\n## Requirements\n\n### req-web-001: Show\n\nIt shall show and shall hide.\n\n- Status: proposed\n' > app/docs/requirements/web.md
  git add app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  assert_deny "Drift check: a requirement this commit adds or rewrites has more than one \"shall\" (app/docs/requirements/web.md: req-web-001: 2 \"shall\"s). Split it into requirements with one \"shall\" each; error or rejection behaviour is its own requirement."
  git commit -q -m 'Two shalls, already there'
  printf 'More scope.\n' >> app/docs/requirements/web.md
  git add app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "component: a table that can't be parsed denies with the reason" mono; then
  stage docs/requirements/auth.md
  printf '# Web\n\n## Areas\n\n| Code | Area | File |\n|---|---|---|\n| WEB | Web | web.md |\n' > "$WEB_README"
  git add "$WEB_README"
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_table "$WEB_README: line 7: cannot parse Area row: | WEB | Web | web.md |")"
  printf '<<<<<<< ours\n' > "$WEB_README"
  git add "$WEB_README"
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_table "$WEB_README: line 1: a merge conflict marker")"
  printf '# Web\n' > "$WEB_README"
  git add "$WEB_README"
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_table "$WEB_README: no \"## Areas\" section")"
  printf '# Web\n\n## Areas\n\nweb | Web | web.md\n' > "$WEB_README"
  git add "$WEB_README"
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_table "$WEB_README: line 5: a table row must start with \"|\"")"
  case_end
fi

if case_start "component: a table that can't be parsed at HEAD never reads as allow" mono; then
  printf '# Web\n' > "$WEB_README"
  git add "$WEB_README"
  git commit -q -m 'Break the table'
  area_table 'web web.md /src/' > "$WEB_README"
  git add "$WEB_README"
  stage app/src/web.ts app/docs/requirements/web.md
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "Drift check can't read a Component's Area table at HEAD ($WEB_README: no \"## Areas\" section), so it can't tell which Area owns the files this commit changes. Fix that file, commit the fix on its own, then make this commit."
  git reset -q app/src/web.ts
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "component: a table that can't be read fails the hook" mono; then
  stage app/src/web.ts docs/requirements/auth.md
  run_hook_with_git 'case " $* " in *" cat-file --batch "*) exit 128 ;; esac' "$(with_trailers)"
  assert_failed
  case_end
fi

if case_start "component: a commit that installs a Component answers with its area file" owned; then
  component app web
  run_hook Bash 'git commit -m "Conform app"'
  assert_allow
  case_end
fi

if case_start "component: an amend is judged by the tables at HEAD's parent" mono; then
  write_and_stage app/src/web.ts changed
  commit_side 'Change web'
  stage docs/requirements/auth.md
  run_hook Bash 'git commit --amend -m "Change web"'
  assert_deny "$DENY_WEB"
  run_hook Bash 'git commit --amend -m "Change web" -m "Requirements: restored — req-web-001"'
  assert_allow
  case_end
fi

if case_start "component: a merge resolution is held to the Component's Area" mono; then
  branch_feature
  write_and_stage app/src/web.ts theirs
  leave_feature
  start_merge
  write_and_stage app/src/web.ts resolved
  run_hook Bash 'git commit -m Merge'
  assert_deny "$(deny_areas_for "$MERGE_CHANGES" 'web web.md app/src/web.ts' | sed 's|needs docs/|needs app/docs/|')"
  run_hook Bash 'git commit -m Merge -m "Requirements: restored — req-web-001"'
  assert_allow
  case_end
fi

if case_start "component: trace: a commit breaking a Component's Verification is denied, also from inside it" mono; then
  mkdir -p app/tests
  printf 'test "req-web-001 shows"\n' > app/tests/web.test.sh
  printf -- '\nThe system shall show.\n\n- Status: implemented\n- Verification: test: tests/web.test.sh "req-web-001 shows"\n' >> app/docs/requirements/web.md
  git add app
  git commit -q -m 'Trace web'
  git mv app/tests/web.test.sh app/tests/show.test.sh
  cd app || exit 1
  run_hook Bash 'git commit -m "Rename web test"'
  assert_deny "$(deny_trace 'app/docs/requirements/web.md: req-web-001: app/tests/web.test.sh is not a tracked file')"
  case_end
fi

if case_start "component: trace: a Verification path that leaves its Component is checked" mono; then
  # Not a test by its name: only the Verification makes the file matter.
  mkdir -p shared
  printf 'echo "req-web-001 shows"\n' > shared/show.sh
  printf -- '\nThe system shall show.\n\n- Status: implemented\n- Verification: test: ../shared/show.sh "req-web-001 shows"\n' >> app/docs/requirements/web.md
  git add shared app
  git commit -q -m 'Trace web'
  git mv shared/show.sh shared/shows.sh
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_deny "$(deny_trace 'app/docs/requirements/web.md: req-web-001: shared/show.sh is not a tracked file')"
  sed -i.bak 's|shared/show\.sh|shared/shows.sh|' app/docs/requirements/web.md
  rm app/docs/requirements/web.md.bak
  git add app
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  case_end
fi

if case_start "component: the commit path starts no more processes for each Component" mono; then
  # Every program the hook starts, logged by a shim ahead of it on the PATH.
  shim="$REPO.shim"
  log="$REPO.starts"
  mkdir -p "$shim"
  for tool in git perl bash cat mktemp rm mkdir; do
    printf '#!%s\nprintf "%%s\\n" %s >> "%s"\nexec "%s" "$@"\n' \
      "$BASH" "$tool" "$log" "$(command -v "$tool")" > "$shim/$tool"
    chmod +x "$shim/$tool"
  done
  # starts <component>...: the program starts for a commit that changes, moves
  # and deletes a file in each of the Components.
  starts() {
    local dir path="$PATH"
    for dir in "$@"; do
      echo more > "$dir/src/more.ts"
      echo '/vendored/' > "$dir/docs/requirements/.drift-ignore"
      git add "$dir/src/more.ts" "$dir/docs/requirements/.drift-ignore"
    done
    git commit -q -m 'More files'
    for dir in "$@"; do
      move "$dir"/src/???.ts "$dir/src/moved.ts"
      git rm -q "$dir/src/more.ts"
    done
    : > "$log"
    PATH="$shim:$PATH"
    run_hook Bash "$(with_trailers "$TRAILER")"
    PATH="$path"
    assert_allow
    wc -l < "$log" > "$log.count"
    git reset -q --hard HEAD
  }
  drift_ignore_in app 'gen/'
  starts app
  one="$(< "$log.count")"
  component two two
  component three tri
  component four for
  drift_ignore_in two 'gen/'
  drift_ignore_in three 'gen/'
  drift_ignore_in four 'gen/'
  git commit -q -m 'Three more Components'
  git mv app/src/web.ts app/src/web.ts 2>/dev/null || true
  starts two three four
  [ "$one" -gt 10 ] || fail "the shims logged only $one starts"
  [ "$(< "$log.count")" -eq "$one" ] || fail "starts grew from $one to $(< "$log.count") with more Components"
  case_end
fi

# unclaimed: source no Area claims needs an area file of its own Component.

# deny_unclaimed <files> <folder> [<files> <folder>...]: the message for source
# no Area claims, for each folder whose area files didn't answer.
deny_unclaimed() {
  local message
  message="$(deny_1 "$1")"
  message="${message/in docs\/requirements\//in $2docs\/requirements\/}"
  shift 2
  while [ $# -gt 0 ]; do
    message="${message/. Update the affected/, and source files ($1) but none in $2docs\/requirements\/. Update the affected}"
    shift 2
  done
  echo "$message"
}

if case_start "component: unclaimed: only the Component's own area file answers" mono; then
  stage app/tool.ts docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed app/tool.ts app/)"
  run_hook Bash "$(with_trailers "$TRAILER")"
  assert_allow
  stage app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "component: unclaimed: a file outside every Component needs a root area file" mono; then
  stage tools/x.sh app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed tools/x.sh '')"
  stage docs/requirements/auth.md
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "component: unclaimed: the message names each folder that hasn't answered" mono; then
  stage app/tool.ts tools/x.sh
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed app/tool.ts app/ tools/x.sh '')"
  case_end
fi

if case_start "component: unclaimed: a trailer naming an Area answers only in that Area's folder" mono; then
  # req-aut-004 and aut are the root's; web is app's.
  write_and_stage docs/requirements/auth.md "$(printf '# Auth\n\n## Requirements\n\n### req-aut-004: Lock\n\nThe system shall lock.\n\n- Status: approved\n')"
  write_and_stage app/docs/requirements/web.md "$(printf '# web\n\n## Requirements\n\n### req-web-001: Show\n\nThe system shall show.\n\n- Status: approved\n')"
  git commit -q -m 'Give the requirements statements'
  stage app/tool.ts
  for LINE in "$UNCHANGED_AUT" 'Requirements: restored — req-aut-004' 'Requirements: unchanged (zzz) — pure rename, no behaviour'; do
    run_hook Bash "$(with_trailers "$LINE")"
    assert_deny "$(deny_unclaimed app/tool.ts app/)"
  done
  for LINE in 'Requirements: unchanged (web) — pure rename, no behaviour' 'Requirements: restored — req-web-001' "$TRAILER"; do
    run_hook Bash "$(with_trailers "$LINE")"
    assert_allow
  done
  # The root's unclaimed source goes the same way.
  git reset -q app/tool.ts
  stage tools/x.sh
  run_hook Bash "$(with_trailers 'Requirements: unchanged (web) — pure rename, no behaviour')"
  assert_deny "$(deny_unclaimed tools/x.sh '')"
  run_hook Bash "$(with_trailers "$UNCHANGED_AUT")"
  assert_allow
  case_end
fi

if case_start "component: unclaimed: the nearest conformed Component answers" mono; then
  write_and_stage app/src/inner/.scratch/f/issues/01-a.md ticket
  component lib/core cor
  component app/src/inner/deeper dpr
  git commit -q -m 'More Components'
  # inner has no Requirements, so it is part of app.
  stage app/src/inner/x.sh app/docs/requirements/web.md
  run_hook Bash "$(with_trailers 'Requirements: unchanged (web) — pure rename, no behaviour')"
  assert_allow
  git reset -q --hard
  stage app/src/inner/deeper/x.sh app/docs/requirements/web.md
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed app/src/inner/deeper/x.sh app/src/inner/deeper/)"
  case_end
fi

if case_start "component: unclaimed: a merge resolution is held to the file's Component" mono; then
  branch_feature
  write_and_stage app/tool.ts theirs
  leave_feature
  start_merge
  write_and_stage app/tool.ts resolved
  stage docs/requirements/auth.md
  run_hook Bash 'git commit -m Merge'
  expected="$(deny_unclaimed app/tool.ts app/)"
  assert_deny "${expected/this commit changes/this merge\'s resolution changes}"
  case_end
fi

# exempt: .scratch/ anywhere, each conformed Component's docs/, and each
# Component's drift ignore file.

if case_start "component: exempt: .scratch/ at any depth" mono; then
  stage app/.scratch/x/a.py app/src/.scratch/b.py lib/deep/.scratch/c/d.py
  run_hook Bash "$(with_trailers)"
  assert_allow
  stage tools/.scratchy/e.py
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed tools/.scratchy/e.py '')"
  case_end
fi

if case_start "component: exempt: a Component's docs/, and no other docs/ folder" mono; then
  write_and_stage lib/.scratch/f/issues/01-a.md ticket
  commit_side 'A Component with no Requirements'
  stage app/docs/conf.py app/docs/img/a.png
  run_hook Bash "$(with_trailers)"
  assert_allow
  stage app/src/docs/x.py lib/docs/y.py
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_areas 'web web.md app/src/docs/x.py' | sed 's|needs docs/|needs app/docs/|')"
  git reset -q app/src/docs/x.py
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed lib/docs/y.py '')"
  case_end
fi

if case_start "component: exempt: a commit can't exempt an old file by making its folder a Component" mono; then
  write_and_stage tools/docs/gen.py old
  commit_side 'Add a generator'
  stage tools/docs/gen.py
  component tools tls
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed tools/docs/gen.py '')"
  case_end
fi

if case_start "component: drift-ignore: patterns are relative to the Component and reach nothing outside it" mono; then
  component lib/core cor
  drift_ignore_in app '/gen/' '*.pb.go' 'vendor/*' '!vendor/patched.js'
  git commit -q -m 'Ignore generated code'
  stage app/gen/a.ts app/deep/b.pb.go app/vendor/c.js
  run_hook Bash "$(with_trailers)"
  assert_allow
  stage app/vendor/patched.js gen/a.ts lib/core/b.pb.go
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed app/vendor/patched.js app/ gen/a.ts '' lib/core/b.pb.go lib/core/)"
  case_end
fi

if case_start "component: drift-ignore: a Component's patterns stop at a nested Component" mono; then
  component app/sub sub
  drift_ignore_in app '*.pb.go'
  git commit -q -m 'Nest a Component'
  stage app/sub/a.pb.go
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed app/sub/a.pb.go app/sub/)"
  case_end
fi

if case_start "component: drift-ignore: read from HEAD, so a commit can't exempt its own files" mono; then
  drift_ignore_in app '*'
  stage app/tool.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$(deny_unclaimed app/tool.ts app/)"
  git commit -q -m 'Ignore everything'
  printf '' > app/docs/requirements/.drift-ignore
  git add app/docs/requirements/.drift-ignore
  stage app/tool.ts app/src/web.ts
  run_hook Bash "$(with_trailers)"
  assert_allow
  case_end
fi

if case_start "component: install: the commit that installs the workflow with Components passes, and switches it on" seed; then
  write_and_stage src/main.ts main
  write_and_stage app/src/web.ts web
  git commit -q -m 'Add code'
  mkdir -p docs/requirements app/docs/requirements
  area_table > docs/requirements/README.md
  area_table 'web web.md /src/' > app/docs/requirements/README.md
  printf '# Web\n\n## Requirements\n\n### req-web-001: Show\n' > app/docs/requirements/web.md
  printf '/gen/\n' > app/docs/requirements/.drift-ignore
  git add docs app
  run_hook Bash 'git commit -m "Conform the repo"'
  assert_allow
  git commit -q -m 'Conform the repo'
  stage app/src/web.ts
  run_hook Bash "$(with_trailers)"
  assert_deny "$DENY_WEB"
  case_end
fi

# --- summary -----------------------------------------------------------------

# A worker leaves its counts for the parent, which prints the summary.
if [ "$MODE" = worker ]; then
  echo "$SEEN $SKIPPED" > "$WORK/worker-$DRIFT_TEST_WORKER.count"
  exit 0
fi
print_summary "$PASSED" "$FAILED" "$SKIPPED"
