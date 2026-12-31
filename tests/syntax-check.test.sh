#!/usr/bin/env bash
# Covers: always .claude/hooks/syntax-check.sh
# Tests .claude/hooks/syntax-check.sh: which shell scripts its syntax check
# covers, and which of the later checks it runs for a change. Each case builds
# a scratch repo, feeds the hook a commit command on stdin with the repo as
# CLAUDE_PROJECT_DIR, and checks the exit code and what the error names. The
# syntax cases' repos have no tests/, so the hook stops after those checks.
#   bash tests/syntax-check.test.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$ROOT/.claude/hooks/syntax-check.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
failed=0

new_repo() {   # new_repo <name>
  r="$tmp/$1"; mkdir -p "$r"; cd "$r" || exit 1
  git init -q -b main; git config core.autocrlf false
}
bad() { mkdir -p "$(dirname "$1")"; printf 'f() {\n' > "$1"; }
good() { mkdir -p "$(dirname "$1")"; printf 'f() { :; }\n' > "$1"; }
expect() {   # expect <name> <exit-code> [file the error must name]
  out="$(echo 'git commit -m x' | CLAUDE_PROJECT_DIR="$r" bash "$HOOK" 2>&1)"; code=$?
  if [ "$code" = "$2" ] && { [ -z "${3:-}" ] || printf '%s' "$out" | grep -qF "$3"; }; then
    echo "ok   - $1"
  else
    echo "FAIL - $1: exit $code, want $2${3:+ naming $3}; output: $out"; failed=1
  fi
}

new_repo nested;   bad skills/x/run.sh; git add -A;     expect "tracked script in any folder is checked" 2 skills/x/run.sh
new_repo untracked; bad lib/new.sh;                     expect "untracked script is checked" 2 lib/new.sh
new_repo ignored;  bad build/gen.sh; printf 'build/\n' > .gitignore; expect "ignored script is skipped" 0
new_repo spaces;   good 'my dir/ok.sh'; bad 'my dir/b ad.sh'; expect "path with spaces is checked" 2 'my dir/b ad.sh'
new_repo clean;    good hooks/a.sh; good skills/y/b.sh; git add -A; expect "valid scripts pass" 0
split() { mkdir -p "$(dirname "$1")"; printf 'for f in $(%s .scratch -name x); do :; done\n' "$2" > "$1"; }
new_repo splitls;   split lib/t.sh ls;               expect "for loop over \$(ls) in lib/ is refused" 2 lib/t.sh:1
new_repo splitfind; split skills/z/f.sh find;        expect "for loop over \$(find) in a skill script is refused" 2 skills/z/f.sh:1
new_repo readfind;  mkdir -p lib; printf 'while IFS= read -r f; do :; done < <(find . -name x)\n' > lib/t.sh; expect "while read over find passes" 0
new_repo splitout;  split tests/t.sh ls;             expect "for loop outside skills/ and lib/ is not checked" 0
new_repo other;    bad lib/x.sh
out="$(echo 'git status' | CLAUDE_PROJECT_DIR="$r" bash "$HOOK" 2>&1)"
if [ $? = 0 ]; then echo "ok   - a command that isn't a commit passes"; else echo "FAIL - non-commit command was blocked: $out"; failed=1; fi

# The checks after the syntax check, run from stand-ins in a scratch repo's
# tests/: a copy of the real runner, a templates suite that fails while a file
# `broken-template` exists, and a drift check suite that covers hooks/d.sh,
# logs that it ran and fails while a file `broken-smoke` exists.
guarded() {   # guarded <name>: such a repo, committed
  new_repo "$1"; mkdir -p tests hooks docs; cp "$ROOT/tests/all.sh" tests/all.sh
  printf '%s\n' broken-template broken-smoke smoke-ran templates-ran > .gitignore
  printf '%s\n' '#!/usr/bin/env bash' '# Covers: templates/' 'touch templates-ran' \
    '[ ! -f broken-template ] || { echo "FAIL - template"; exit 1; }' > tests/templates.test.sh
  printf '%s\n' '#!/usr/bin/env bash' '# Covers: hooks/d.sh' 'echo "$*" >> smoke-ran' \
    '[ ! -f broken-smoke ] || { echo "FAIL - smoke: case"; exit 1; }' > tests/drift-check.test.sh
  good hooks/d.sh; echo x > docs/a.md; mkdir templates; echo x > templates/t.md
  git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
}
smoke_ran() {   # smoke_ran <name> <yes|no>
  local ran=no; [ -f "$r/smoke-ran" ] && ran=yes
  if [ "$ran" = "$2" ]; then echo "ok   - $1"; else echo "FAIL - $1: smoke cases ran: $ran, want $2"; failed=1; fi
}
guarded docsonly; echo y >> docs/a.md; touch broken-smoke
expect "a docs-only change passes without the smoke cases" 0;   smoke_ran "a docs-only change runs no smoke case" no
if [ -f "$r/templates-ran" ]; then echo "ok   - a docs-only change still runs the template checks"
else echo "FAIL - a docs-only change ran no template check"; failed=1; fi
guarded covered; echo '# edit' >> hooks/d.sh; touch broken-smoke
expect "a failing smoke case blocks a change the drift suite covers" 2 "FAIL - smoke: case"
guarded passing; echo '# edit' >> hooks/d.sh; git add -A
expect "a covered change with passing smoke cases passes" 0;    smoke_ran "a staged covered change runs the smoke cases" yes
if [ "$(cat "$r/smoke-ran" 2>/dev/null)" = smoke: ]; then echo "ok   - only the smoke: cases are asked for"
else echo "FAIL - the drift suite got: $(cat "$r/smoke-ran" 2>/dev/null)"; failed=1; fi
guarded newfile; good hooks/new.sh; touch broken-smoke
expect "a new file no header covers runs the smoke cases" 2 "FAIL - smoke: case"
guarded template; echo y >> docs/a.md; touch broken-template
expect "a broken template blocks even a docs-only change" 2 "FAIL - template"
guarded norunner; rm tests/all.sh; touch broken-smoke
expect "without a runner to select with, the smoke cases run" 2 "FAIL - smoke: case"
guarded stale; git rm -q --cached hooks/d.sh; rm hooks/d.sh; touch broken-smoke
expect "when the runner can't select, the smoke cases run" 2 "FAIL - smoke: case"

# Every real suite's `# Covers:` header (read by tests/all.sh --since): each
# suite has one, and each pattern matches a tracked file, asked of git itself.
headers=0 stale=""
for suite in "$ROOT"/tests/*.test.sh; do
  covers="$(tr -d '\r' < "$suite" | sed -n '/^[^#]/q; s/^# Covers://p')"
  if [ -z "$covers" ]; then stale+=" ${suite#"$ROOT"/}: no # Covers: header;"; continue; fi
  headers=$((headers + 1))
  read -ra pats <<< "$covers"
  for p in "${pats[@]}"; do
    [ "$p" = always ] && continue
    [ -n "$(git -C "$ROOT" ls-files -- "$p")" ] || stale+=" ${suite#"$ROOT"/}: '$p' matches no tracked file;"
  done
done
if [ "$headers" -gt 0 ] && [ -z "$stale" ]; then echo "ok   - every suite's # Covers: patterns match tracked files ($headers suites)"
else echo "FAIL - # Covers: headers:${stale:- no suite found}"; failed=1; fi

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
