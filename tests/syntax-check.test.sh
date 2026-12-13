#!/usr/bin/env bash
# Covers: always .claude/hooks/syntax-check.sh
# Tests .claude/hooks/syntax-check.sh: which shell scripts its syntax check
# covers. Each case builds a scratch repo, feeds the hook a commit command on
# stdin with the repo as CLAUDE_PROJECT_DIR, and checks the exit code and the
# file named in the error. The scratch repos have no tests/, so the hook stops
# after the syntax check.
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
