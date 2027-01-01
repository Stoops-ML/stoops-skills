#!/usr/bin/env bash
# PROTOTYPE (mechanical-checks ticket 06): runs each case against the commit-msg
# hook in scratch repos and prints what happened.
#   bash .scratch/mechanical-checks/prototype/try.sh
# A WRONG line is a case the hook gets wrong: the finding, not a broken script.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export STOOPS_ROOT="$(cd "$HERE/../../.." && pwd)"
export CLAUDECODE=1
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# A repo that has adopted the workflow, with the hook installed.
fresh() {
  cd "$tmp" && rm -rf r wt && git init -q -b main r && cd r || exit 1
  git config user.name t; git config user.email t@example.com; git config core.autocrlf false
  mkdir -p docs/requirements
  echo '# Requirements' > docs/requirements/README.md
  echo '# Area' > docs/requirements/area.md
  echo one > app.sh
  git add -A && CLAUDECODE= git commit -qm init
  install_stub
}
install_stub() { cp "$HERE/commit-msg.sh" .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; }
# A hook of the repo's own that says it ran, then exits with $2.
own_hook() { printf '#!/bin/sh\necho ran >> "$(git rev-parse --git-dir)/own-ran"\nexit %s\n' "$2" > "$1"; chmod +x "$1"; }
# Commits source with a trailer or without ($@), then says whether the repo's
# own hook ran too.
with_own() {
  local status=0
  rm -f .git/own-ran; change app.sh
  git commit -qm x "$@" || status=$?
  [ -f .git/own-ran ] && echo "        its own hook ran" || echo "        its own hook did NOT run"
  return $status
}
# try, showing the with_own line.
try_own() {
  local want="$1" label="$2" got=pass out; shift 2
  with_own "$@" > "$tmp/out" 2>&1 || got=block
  local mark=ok; [ "$got" = "$want" ] || mark=WRONG
  printf '%-5s %-5s (want %-5s) %s\n' "$mark" "$got" "$want" "$label"
  grep 'its own hook' "$tmp/out"
}
# try <what should happen: pass|block> <label> <command>...
try() {
  local want="$1" label="$2" got=pass out; shift 2
  out="$("$@" 2>&1)" || got=block
  local mark=ok; [ "$got" = "$want" ] || mark=WRONG
  printf '%-5s %-5s (want %-5s) %s\n' "$mark" "$got" "$want" "$label"
  case "$out" in *"Drift check"*) printf '        %.110s\n' "${out#*Drift check}" ;; esac
}
change() { echo "$RANDOM$RANDOM" >> "$1"; git add "$1"; }
bare='Requirements: unchanged — a prototype trial commit'

echo "-- plain"
fresh; change app.sh
try block "source with no trailer" git commit -qm x
try pass  "source with a trailer" git commit -qm x -m "$bare"
change app.sh
try pass  "--trailer" git commit -qm x --trailer "$bare"

echo "-- -a and paths (git hands the hook a temporary index)"
fresh; echo two >> app.sh
try block "-a, unstaged source" git commit -qam x
try block "paths, unstaged source" git commit -qm x app.sh
echo more >> docs/requirements/area.md
try pass  "-a, source and area file" git commit -qam x

echo "-- amend"
fresh; change app.sh; change docs/requirements/area.md; git commit -qm both
change app.sh
try pass  "amend adds source to a commit that has its area file" git commit -q --amend --no-edit
fresh; change app.sh; git commit -qm x -m "$bare"
try block "amend rewords and drops the trailer" git commit -q --amend -m reworded
fresh; change app.sh; git commit -qm x -m "$bare"
try pass  "amend, message only, --no-edit" git commit -q --amend --no-edit

echo "-- merge"
merge_repo() {
  fresh
  git switch -qc side; change app.sh; CLAUDECODE= git commit -qm side
  git switch -q main; echo x > other.md; git add other.md; git commit -qm other
}
merge_repo
try pass  "git merge, automatic: nothing was written by hand" git merge --no-ff -q side -m m
fresh
git switch -qc side; echo side > app.sh; CLAUDECODE= git commit -qam side
git switch -q main; echo main > app.sh; CLAUDECODE= git commit -qam main
git merge -q side >/dev/null 2>&1
echo resolved > app.sh; git add app.sh
try block "conflict resolved by hand, no trailer" git commit -q --no-edit
try pass  "conflict resolved by hand, --no-edit and --trailer" git commit -q --no-edit --trailer "$bare"

echo "-- worktree"
fresh; git worktree add -q ../wt -b wt; cd ../wt || exit 1; change app.sh
try block "source with no trailer" git commit -qm x
try pass  "source with a trailer" git commit -qm x -m "$bare"

echo "-- a repo that already has a commit-msg hook, or sets core.hooksPath"
config_stub() {
  git config hook.drift.event commit-msg
  git config hook.drift.command "bash '$HERE/commit-msg.sh'"
}
fresh; rm .git/hooks/commit-msg
mkdir .husky; own_hook .husky/commit-msg 0
git config core.hooksPath .husky
install_stub
try_own block "stub in .git/hooks with core.hooksPath set"
config_stub
try_own block "config-based stub beside core.hooksPath: no trailer"
try_own pass  "  trailer, own hook passes" -m "$bare"
own_hook .husky/commit-msg 1
try_own block "  trailer, own hook fails" -m "$bare"
fresh; own_hook .git/hooks/commit-msg 0; config_stub
try_own block "config-based stub beside .git/hooks/commit-msg: no trailer"
try_own pass  "  trailer, own hook passes" -m "$bare"
own_hook .git/hooks/commit-msg 1
try_own block "  trailer, own hook fails" -m "$bare"

echo "-- ways past the hook"
fresh; change app.sh
try block "--no-verify" git commit -qm x --no-verify
fresh; git switch -qc side; change app.sh; CLAUDECODE= git commit -qm side; git switch -q main
try block "cherry-pick of an unchecked commit (the parser passes it too)" git cherry-pick side

echo "-- whose commit"
fresh; change app.sh
try pass  "yours (no CLAUDECODE)" env -u CLAUDECODE git commit -qm x

echo "-- finding the plugin"
fresh; change app.sh
try block "real install, via claude plugin list --json" env -u STOOPS_ROOT git commit -qm x
change app.sh
try pass  "real install, trailer" env -u STOOPS_ROOT git commit -qm x -m "$bare"
change app.sh
try block "no claude on PATH: blocked, not skipped" env -u STOOPS_ROOT PATH="$(dirname "$(command -v git)"):/usr/bin" git commit -qm x -m "$bare"
echo; echo "time of claude plugin list --json:"; TIMEFORMAT='  %Rs'; time claude plugin list --json >/dev/null
