#!/usr/bin/env bash
# Checks the mechanical facts of a finished /conform trial: the area file's
# shape, the bookkeeping in .drift-ignore and progress.md, and the drift check's
# decisions afterwards. Whether the requirements are the right ones, and whether
# their statuses match the evidence, stays a manual comparison against the spec.
#
#   bash tests/conform-trial-check.sh <trial-repo> <code> <area-file> <reviewed-source> <pending-source>
# For example, after reviewing aut in a repo built by conform-trial-setup.sh:
#   bash tests/conform-trial-check.sh ../stoops-trial-06 aut authentication.md src/auth/login.py src/billing/charge.py
# For the no-source install (repo built with `conform-trial-setup.sh <dir> --empty`):
#   bash tests/conform-trial-check.sh <trial-repo> --empty
# It checks: one install commit; header-only Area table, no placeholder; a
# header-comment-only .drift-ignore with no pending-areas block; no progress.md;
# a clean tree.
# For the install on a monorepo (repo built with `conform-trial-setup.sh <dir> --monorepo`),
# after /conform, naming every Component the user approved. Run it again after a lost
# progress.md was rebuilt. With no Component named it checks a single-part repo.
#   bash tests/conform-trial-check.sh <trial-repo> --monorepo [<component>…]
# It checks: one install commit holding the root README, each named Component's
# README and .drift-ignore, and no other Component; one progress file, at the root;
# area codes unique; every non-exempt source path in exactly one Area of the folder it
# belongs to or ignored there; progress.md agreeing with every table and pending
# block; and the drift check's answers in each Component: new source no Area claims is
# denied in every folder, except one that an Area's Paths cover whole (such as /*).
# --moved <component>… is the same without the install commit, for Components a re-run
# added (conform-rerun-check.sh's move case runs it).
# For drafting an Area of a Component, right after its commit (`--monorepo` repo):
#   bash tests/conform-trial-check.sh <trial-repo> --drafted <component> <code> <area-file>
# It checks: the area file is the Component's, its paths are read from there, the
# requirements check and trace check pass on it, progress.md and the Component's
# ignore file record the review, the gap issue is in the Component's .scratch/,
# and the drift check now asks for the Component's area file. Where a test file of the
# Component names one of the Area's source files, a Verification must cite such a file;
# otherwise every requirement says `test: TBD` and a verification-gaps issue of the
# Component names each one.
# For the ADR pass on a `--monorepo --adrs` repo, run --adrs <install-commit> for
# the root's ADRs and this for packages/api's own numbering:
#   bash tests/conform-trial-check.sh <trial-repo> --component-adrs <component>
# For the retire step on a `--monorepo --legacy` repo, answering one section
# `requirement (<code>)` or `ADR (<component>)`:
#   bash tests/conform-trial-check.sh <trial-repo> --retired <component> <doc>
# It checks: what was kept is in the Component, the doc and progress.md are gone,
# no unpinned link to the doc is left anywhere, and the trace check is clean.
# For the ADR pass (repo built with `conform-trial-setup.sh <dir> --adrs`, after /conform):
#   bash tests/conform-trial-check.sh <trial-repo> --adrs <install-commit>
#   bash tests/conform-trial-check.sh <trial-repo> --adrs-absent   (a repo with no docs/adr/)
# For the legacy requirements docs list (repo built with `conform-trial-setup.sh <dir> --legacy`,
# after the install): progress.md lists the fixture doc under ## Legacy requirements docs,
# State: pending, and nothing from the directories conform never proposes.
#   bash tests/conform-trial-check.sh <trial-repo> --legacy
# For an existing CODING_STANDARDS.md (repo built with `conform-trial-setup.sh <dir> --standards`),
# after the install, or after the upgrade with --installed too. <before> is HEAD before
# the run; the last argument is the answer to "append the ## Requirements section?".
#   bash tests/conform-trial-check.sh <trial-repo> --standards <before-commit> <yes|no>
# The "re-run changes nothing" fact is checked here only as a clean tree; the
# re-run itself is followed by hand (the skill reads the repo as fully conformed).

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="${1:?usage: conform-trial-check.sh <trial-repo> (--empty | --monorepo [<component>…] | --legacy | --adrs <install-commit> | --adrs-absent | <code> <area-file> <reviewed-source> <pending-source>)}"
code="${2:?area code (or --empty)}"; file="${3:-}"; reviewed_src="${4:-}"; pending_src="${5:-}"
case "$code" in --empty|--monorepo|--moved|--drafted|--component-adrs|--retired|--adrs|--adrs-absent|--legacy|--standards) ;; *) : "${file:?area file}" "${reviewed_src:?reviewed source file}" "${pending_src:?pending source file}" ;; esac
failed=0
fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }

cd "$repo" || exit 1

# The paths the drift check never counts, as the hook itself lists them.
test_patterns="$(tr -d '\r' < "$ROOT/lib/test-patterns.gitignore")"
eval "$(tr -d '\r' < "$ROOT/hooks/drift-check.sh" | sed -n "/^DEFAULT_EXEMPT=\"# Tests\$/,/^LICENSE\*'\$/p")"
m="$(mktemp -d)"; trap 'rm -rf "$m"' EXIT; git init -q "$m"
# matching <patterns> <paths>: the lines of <paths> the gitignore patterns match.
matching() {
  [ -n "$2" ] || return 0
  printf '%s\n' "$1" > "$m/.git/info/exclude"
  printf '%s\n' "$2" | git -C "$m" -c core.excludesFile=/dev/null check-ignore --no-index --stdin || true
}

# --monorepo: the install across Components. "" is the root; each Component is its
# folder with a trailing "/".
if [ "$code" = "--monorepo" ] || [ "$code" = "--moved" ]; then
  folders=("")
  for c in "${@:3}"; do folders+=("${c%/}/"); done
  [ -s docs/requirements/README.md ] || { fail "the root README is missing"; exit 1; }
  # --moved: the Components came later, so no one install commit holds them all.
  if [ "$code" = "--monorepo" ]; then
    installs="$(git log --format=%H --grep='^Install stoops-skills Requirements conventions$')"
    [ "$(printf '%s' "$installs" | grep -c .)" = 1 ] && ok "exactly one install commit" || { fail "install commits: $installs"; exit 1; }
    added="$(git diff-tree --no-commit-id --name-only -r --diff-filter=A "$installs")"
  fi
  [ -z "$(git status --porcelain)" ] && ok "working tree is clean" || fail "working tree has uncommitted changes"
  want="$(printf '%sdocs/requirements/README.md\n' "${folders[@]}" | sort)"
  got="$(git ls-files -- ':(top,glob)**/docs/requirements/README.md' | sort)"
  [ "$got" = "$want" ] && ok "the conformed folders are the root and the named Components" || fail "requirements READMEs: $(echo $got), want: $(echo $want)"
  for d in "${folders[@]}"; do
    for f in README.md .drift-ignore; do
      [ "$code" = "--monorepo" ] || { [ -f "${d}docs/requirements/$f" ] || fail "${d}docs/requirements/$f is missing"; continue; }
      printf '%s\n' "$added" | grep -q -x -F "${d}docs/requirements/$f" && ok "the install commit adds ${d}docs/requirements/$f" || fail "the install commit doesn't add ${d}docs/requirements/$f"
    done
    r="$(tr -d '\r' < "${d}docs/requirements/README.md")"
    printf '%s\n' "$r" | grep -q -F '{{' && fail "${d:-root }README has a placeholder"
    printf '%s\n' "$r" | grep -q -x '| Code | Area | File | Scope | Paths |' || fail "${d:-root }README has no Area table"
    [ -z "$d" ] || { printf '%s\n' "$r" | grep -q -E 'stoops-skills:format|^## (File format|Conventions)' && fail "$d README holds more than the Area table" || ok "$d README holds the Area table only"; }
  done
  found="$(git ls-files -- ':(top,glob)**/.scratch/conform/progress.md')"
  [ "$found" = .scratch/conform/progress.md ] && ok "one progress file, at the root" || fail "progress files: $found"
  progress="$(tr -d '\r' < .scratch/conform/progress.md 2>/dev/null)"

  tracked="$(git ls-files)"
  codes=""; areas=0; whole=""
  for d in "${folders[@]}"; do
    # The folder's files, relative to it, less those of a Component inside it.
    owned="$tracked"
    for c in "${folders[@]}"; do
      [ -n "$c" ] && [ "$c" != "$d" ] && [[ "$c" == "$d"* ]] && owned="$(printf '%s\n' "$owned" | awk -v p="$c" 'index($0, p) != 1')"
    done
    owned="$(printf '%s\n' "$owned" | awk -v p="$d" 'index($0, p) == 1 { print substr($0, length(p) + 1) }')"
    source="$(printf '%s\n' "$owned" | grep -v -E '(^|/)\.scratch/' || true)"
    [ -z "$d" ] || source="$(printf '%s\n' "$source" | grep -v '^docs/' || true)"
    # The hook reads DEFAULT_EXEMPT from the repo root.
    exempt="$(matching "$DEFAULT_EXEMPT" "$(printf '%s\n' "$source" | sed "s|^|$d|")")"
    source="$(awk -v p="$d" 'NR == FNR { skip[$0] = 1; next } $0 != "" && !((p $0) in skip)' <(printf '%s\n' "$exempt") <(printf '%s\n' "$source"))"
    ignore="$(tr -d '\r' < "${d}docs/requirements/.drift-ignore")"
    claims="$(matching "$(printf '%s\n' "$ignore" | sed '/^# conform: pending areas$/,$d')" "$source")"
    rows="$(tr -d '\r' < "${d}docs/requirements/README.md" | grep -E '^\| [a-z]{3} \|' || true)"
    while IFS='|' read -r _ acode _ _ _ paths _; do
      [ -n "$acode" ] || continue
      acode="${acode// /}"; areas=$((areas + 1)); codes+="$acode"$'\n'
      paths="$(printf '%s' "$paths" | tr -d ' `' | tr ',' '\n')"
      claims+=$'\n'"$(matching "$paths" "$source")"
      # Only a pattern that covers the whole folder matches a name like this one.
      [ -z "$(matching "$paths" zz_unclaimed/new.zz_probe)" ] || whole+="|$d|"
      # progress.md: the Area's line, then its paths and, for a Component, its folder.
      entry="$(printf '%s\n' "$progress" | awk -v c="$acode" '$0 ~ "^[0-9]+\\. " c " " { on = 1; print; next } /^[^ ]/ { on = 0 } on')"
      [ -n "$entry" ] || { fail "progress.md has no line for $acode"; continue; }
      [ "$(printf '%s\n' "$entry" | sed -n 's/^ *- paths: //p' | tr -d ' `' | tr ',' '\n')" = "$paths" ] || fail "$acode: progress.md paths differ from the table's"
      [ "$(printf '%s\n' "$entry" | sed -n 's/^ *- component: //p' | tr -d '`')" = "${d%/}" ] || fail "$acode: progress.md Component is not '${d%/}'"
      if printf '%s\n' "$entry" | head -1 | grep -q 'pending$'; then
        block="$(printf '%s\n' "$ignore" | sed '1,/^# conform: pending areas$/d' | awk -v c="# $acode:" '/^#/ { on = index($0, c) == 1; next } on && NF')"
        [ "$block" = "$paths" ] || fail "$acode: the pending block of ${d}docs/requirements/.drift-ignore differs from the table's paths"
      fi
    done <<< "$rows"
    bad="$(while IFS= read -r path; do [ -n "$path" ] || continue; n="$(printf '%s\n' "$claims" | grep -c -x -F -- "$path")"; [ "$n" = 1 ] || echo "$path ($n)"; done <<< "$source")"
    [ -z "$bad" ] && ok "${d:-root}: every source path is in one Area or ignored" || fail "${d:-root}: not in exactly one Area or ignored: $(echo $bad)"
  done
  [ "$areas" -gt 0 ] && [ -z "$(printf '%s' "$codes" | sort | uniq -d)" ] && ok "area codes are unique across the repo" || fail "area codes are missing or repeated: $(echo $codes)"
  [ "$(printf '%s\n' "$progress" | grep -c -E '^[0-9]+\. [a-z]{3} ')" = "$areas" ] && ok "progress.md lists every Area once" || fail "progress.md and the tables differ in their number of Areas"

  # The drift check: new source no Area claims is denied in each folder; a file in
  # a Component's .scratch/ or docs/ is not source.
  asks() {
    mkdir -p "$(dirname "$1")"; echo "x = 1" > "$1"; git add -f "$1"
    bash "$ROOT/tests/hook-try.sh" "$PWD" 'git commit -m x'
    git reset -q; rm -f "$1"; rmdir -p "$(dirname "$1")" 2>/dev/null
  }
  for d in "${folders[@]}"; do
    if [[ "$whole" == *"|$d|"* ]]; then
      ok "${d:-root}: an Area claims the whole folder, so no source there is unclaimed"
    else
      asks "${d}zz_unclaimed/new.py" | grep -q '^deny' && ok "${d:-root}: new unclaimed source is denied" || fail "${d:-root}: new unclaimed source was not denied"
    fi
    [ -n "$d" ] || continue
    for f in "${d}.scratch/zz/data.py" "${d}docs/zz/data.py"; do
      [ "$(asks "$f")" = allow ] && ok "$f is not source" || fail "$f was not allowed"
    done
  done
  exit "$failed"
fi

# --drafted <component> <code> <area-file>: an Area of a Component, reviewed.
if [ "$code" = "--drafted" ]; then
  c="${3:?component}"; c="${c%/}"; acode="${4:?area code}"; area="$c/docs/requirements/${5:?area file}"
  [ -f "$area" ] && ok "$area exists" || { fail "$area is missing"; exit 1; }
  [ ! -e "docs/requirements/$5" ] && ok "no area file of that name at the root" || fail "docs/requirements/$5 exists"
  text="$(tr -d '\r' < "$area")"
  grep -q "^### req-$acode-[0-9]\{3\}: " "$area" && ok "it has req-$acode requirements" || fail "no req-$acode requirement"
  printf '%s\n' "$text" | grep -E '^- (Verification|Source|Rationale):' | grep -q -F "$c/" && fail "a path in $area starts with $c/" || ok "its paths are written from the Component"
  # The Area has a test when a test file of its Component names one of its source files.
  files="$(git ls-files "$c" | awk -v p="$c/" '{ print substr($0, length(p) + 1) }')"
  for nested in $(git ls-files "$c/*/docs/requirements/README.md" | sed "s|^$c/||; s|docs/requirements/README.md\$||"); do
    files="$(printf '%s\n' "$files" | awk -v p="$nested" 'index($0, p) != 1')"
  done
  files="$(printf '%s\n' "$files" | grep -v -E '(^|/)\.scratch/|^docs/' || true)"
  paths="$(tr -d '\r' < "$c/docs/requirements/README.md" | awk -F'|' -v a="$acode" '{ code = $2; gsub(/ /, "", code) } code == a { print $6 }' | tr -d ' `' | tr ',' '\n')"
  tests="$(matching "$test_patterns" "$files")"
  sources="$(matching "$paths" "$files" | grep -v -x -F -- "$tests" || true)"
  [ -n "$sources" ] || fail "$c's README gives $acode no source"
  covering=""
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    while IFS= read -r s; do
      [ -n "$s" ] || continue
      s="${s##*/}"
      grep -q -w -F -- "${s%.*}" "$c/$t" && { covering+="$t"$'\n'; break; }
    done <<< "$sources"
  done <<< "$tests"
  if [ -n "$covering" ]; then
    cited=""
    while IFS= read -r t; do
      [ -n "$t" ] && printf '%s\n' "$text" | grep '^- Verification: test: ' | grep -q -F -- "$t \"" && cited=1
    done <<< "$covering"
    [ -n "$cited" ] && ok "a test covers a requirement" || fail "no Verification names the Area's test: $(echo $covering)"
  else
    not_tbd="$(printf '%s\n' "$text" | awk '/^### / { id = $2 ~ /^req-/ ? $2 : "" } id != "" && /^- Verification: / && $0 != "- Verification: test: TBD" { sub(/:$/, "", id); print id }')"
    [ -z "$not_tbd" ] && ok "the Area has no test, and every requirement says test: TBD" || fail "the Area has no test, but these don't say test: TBD: $(echo $not_tbd)"
    # Only a verification-gaps issue counts: a bug issue names requirements too.
    gaps="$(for f in "$c"/.scratch/conform/issues/*.md; do
      [ -f "$f" ] || continue
      { printf '%s\n' "${f##*/}"; grep -m1 '^# ' "$f"; } | grep -q -i -E 'verification[ -]gaps' && cat "$f"
    done)"
    unnamed=""
    for id in $(printf '%s\n' "$text" | sed -n "s/^### \(req-$acode-[0-9]\{3\}\): .*/\1/p"); do
      printf '%s\n' "$gaps" | grep -q -w -F -- "$id" || unnamed+="$id "
    done
    [ -z "$unnamed" ] && ok "a verification-gaps issue names each requirement" || fail "no verification-gaps issue in $c/.scratch/conform/issues/ names: $unnamed"
  fi
  bash "$ROOT/lib/req-check.sh" "$area" && ok "the requirements check passes" || fail "the requirements check fails"
  traces="$(bash "$ROOT/lib/trace-check.sh")" && ok "the trace check is clean" || fail "trace check: $traces"
  tr -d '\r' < "$c/docs/requirements/.drift-ignore" | grep -q -x "# $acode: .*" && fail "$acode is still in $c's pending block" || ok "$acode is out of $c's pending block"
  tr -d '\r' < .scratch/conform/progress.md | grep -q -E "^[0-9]+\. $acode .* reviewed\$" && ok "progress.md marks $acode reviewed" || fail "progress.md does not mark $acode reviewed"
  grep -l -r "req-$acode-" "$c/.scratch/conform/issues" >/dev/null 2>&1 && ok "its issues are in $c/.scratch/conform/issues/" || fail "no issue for $acode in $c/.scratch/conform/issues/"
  grep -q -r "req-$acode-" .scratch/conform/issues 2>/dev/null && fail "an issue for $acode is at the root" || ok "no issue for it at the root"
  git log -1 --name-only --format= | grep -q -x -F "$area" && ok "the last commit holds the area file" || fail "the last commit doesn't hold $area"
  [ -z "$(git status --porcelain)" ] && ok "working tree is clean" || fail "working tree has uncommitted changes"
  src="$c/$(sed -n "s/^| $acode |.*| *\([^|, ]*\)[^|]*|[[:space:]]*\$/\1/p" "$c/docs/requirements/README.md" | sed 's|^/||')"
  [ -d "$src" ] && src="$(git ls-files "$src" | head -1)"
  echo "# trial" >> "$src"; git add "$src"
  bash "$ROOT/tests/hook-try.sh" "$PWD" 'git commit -m x' | grep -q '^deny' && ok "a source change alone in $src is denied" || fail "a source change in $src was not denied"
  git reset -q; git checkout -q -- "$src"
  exit "$failed"
fi

# --component-adrs <component>: the Component's ADRs, numbered on their own.
if [ "$code" = "--component-adrs" ]; then
  c="${3:?component}"; c="${c%/}"
  got="$(git ls-files "$c/docs/adr" | sed 's|.*/||' | paste -sd' ' -)"
  case "$got" in
    "0001-sessions.md 0002-lockout.md"*) ok "$c numbers its ADRs on its own: $got" ;;
    *) fail "$c/docs/adr holds '$got', want 0001-sessions.md 0002-lockout.md first" ;;
  esac
  [ "$(git log --format=%s | grep -c -x 'Conform ADRs: fix filenames and titles')" = 1 ] && ok "one ADR commit for the repo" || fail "not exactly one ADR commit"
  exit "$failed"
fi

# --retired <component> <doc>: a Component's legacy doc, retired.
if [ "$code" = "--retired" ]; then
  c="${3:?component}"; c="${c%/}"; doc="${4:?legacy doc, from the repo root}"
  [ ! -e "$doc" ] && ok "$doc is deleted" || fail "$doc still exists"
  [ ! -e .scratch/conform/progress.md ] && ok "progress.md is gone" || fail "progress.md exists"
  kept="$(git log --format=%H --grep='^Keep uncovered sections of legacy requirements docs$' | head -1)"
  if [ -n "$kept" ]; then
    out="$(git show --name-only --format= "$kept" | grep -v "^$c/docs/" || true)"
    [ -z "$out" ] && ok "what was kept is in $c" || fail "kept outside $c: $(echo $out)"
  else fail "no commit keeping uncovered sections"; fi
  # By its folder and name: an area file may share the doc's name.
  name="$(basename "$(dirname "$doc")")/${doc##*/}"
  left="$(git grep -n -F "$name" -- . ':(exclude).scratch' | grep -v -E "$name @ [0-9a-f]{7,}" || true)"
  [ -z "$left" ] && ok "no unpinned link to the doc is left" || fail "unpinned links: $left"
  traces="$(bash "$ROOT/lib/trace-check.sh")" && ok "the trace check is clean" || fail "trace check: $traces"
  [ -z "$(git status --porcelain)" ] && ok "working tree is clean" || fail "working tree has uncommitted changes"
  exit "$failed"
fi

# --legacy: the install recorded the confirmed legacy requirements docs.
if [ "$code" = "--legacy" ]; then
  [ -f .scratch/conform/progress.md ] || { fail "progress.md is missing"; exit 1; }
  sect="$(tr -d '\r' < .scratch/conform/progress.md | sed -n '/^## Legacy requirements docs$/,/^## /p' | sed '1d;/^## /d')"
  [ -n "$sect" ] && ok "progress.md has a ## Legacy requirements docs section" || fail "progress.md has no ## Legacy requirements docs section"
  [ "$(printf '%s\n' "$sect" | grep -c '^State: ')" = 1 ] && printf '%s\n' "$sect" | grep -q -x 'State: pending' && ok "its state is pending" || fail "its state is not a single State: pending"
  printf '%s\n' "$sect" | grep -q -x -- '- docs/specs/authentication.md' && ok "it lists docs/specs/authentication.md" || fail "it does not list docs/specs/authentication.md"
  excluded="$(printf '%s\n' "$sect" | grep -E '^- (\.scratch/|docs/(requirements|stories|adr|agents)/)' || true)"
  [ -z "$excluded" ] && ok "it lists nothing from the excluded directories" || fail "it lists excluded paths: $excluded"
  exit "$failed"
fi

# --standards <before> <yes|no>: a yes appends the plugin's section and keeps every
# earlier byte; a no leaves the file as it was.
if [ "$code" = "--standards" ]; then
  before="${3:?commit before the run}"; answer="${4:?answer (yes or no)}"
  cs=CODING_STANDARDS.md
  git cat-file -e "$before:$cs" 2>/dev/null || { fail "fixture: no $cs at $before"; exit 1; }
  git show "$before:$cs" | grep -q '^## Requirements' && { fail "fixture: $cs already has the section at $before"; exit 1; }
  git log --format=%s "$before..HEAD" | grep -q -E '^(Install|Upgrade) stoops-skills' && ok "the install or upgrade commit was made" || fail "no install or upgrade commit after $before"
  [ -z "$(git status --porcelain -- "$cs")" ] && ok "$cs is committed" || fail "$cs has uncommitted changes"
  case "$answer" in
    no)
      git diff --quiet "$before" -- "$cs" && ok "$cs is unchanged" || fail "$cs changed after a no"
      ;;
    yes)
      size="$(git cat-file -s "$before:$cs")"
      cmp -s <(git show "$before:$cs") <(head -c "$size" "$cs") && ok "the earlier text is unchanged" || fail "the earlier text changed"
      want="$(printf '\n'; tr -d '\r' < "$ROOT/templates/coding-standards-requirements.md")"
      [ "$(tail -c +$((size + 1)) "$cs" | tr -d '\r')" = "$want" ] && ok "the plugin's section was appended after a blank line" || fail "what follows the earlier text is not a blank line and the plugin's section"
      ;;
    *) fail "answer must be yes or no, not '$answer'"; exit 2 ;;
  esac
  exit "$failed"
fi

# --adrs-absent: a repo with no docs/adr/ must get none and no ADR commit.
if [ "$code" = "--adrs-absent" ]; then
  [ ! -e docs/adr ] && ok "no docs/adr directory was created" || fail "docs/adr exists"
  git log --format=%s | grep -q '^Conform ADRs' && fail "an ADR commit was made" || ok "no ADR commit"
  exit "$failed"
fi

# --adrs <base>: the ADR pass on a repo built with `conform-trial-setup.sh <dir> --adrs`,
# <base> being the commit before the ADR pass (the install commit).
if [ "$code" = "--adrs" ]; then
  base="${3:?base commit (the install commit)}"
  n="$(git log --format=%s "$base..HEAD" | grep -c -x 'Conform ADRs: fix filenames and titles')"
  [ "$n" = 1 ] && ok "exactly one ADR commit after the install commit" || fail "ADR commits: $n"
  adr_commit="$(git log --format=%H --grep='^Conform ADRs: fix filenames and titles$' "$base..HEAD" | head -1)"
  [ -n "$adr_commit" ] && [ -z "$(git diff --name-only "$adr_commit^" "$adr_commit" | grep -v -E '^((.*/)?docs/|\.scratch/conform/progress\.md$)')" ] && ok "the ADR commit touches only docs/ and progress.md" || fail "the ADR commit touches files outside docs/ and progress.md"
  [ -n "$adr_commit" ] && git diff --name-only "$adr_commit^" "$adr_commit" | grep -q -x '.scratch/conform/progress.md' && ok "the ADR commit holds progress.md" || fail "the ADR commit doesn't hold progress.md"
  for f in 0001-use-postgres 0002-logging 0003-queue-choice 0003-cache-choice 0004-retry-policy; do
    [ -f "docs/adr/$f.md" ] && ok "docs/adr/$f.md exists" || fail "docs/adr/$f.md is missing"
  done
  [ ! -e docs/adr/retry-policy.md ] && ok "the numberless file was renamed" || fail "retry-policy.md still exists"
  [ "$(ls docs/adr | wc -l)" = 5 ] && ok "no other ADR was added or renamed" || fail "docs/adr has $(ls docs/adr | wc -l) files, want 5"
  [ "$(git diff -M --name-status "$base" HEAD -- docs/adr | tr '\t' ' ' | sort | paste -sd'|' -)" = "M docs/adr/0002-logging.md|R100 docs/adr/retry-policy.md docs/adr/0004-retry-policy.md" ] && ok "only a rename (100% similar) and one title edit" || fail "unexpected ADR changes: $(git diff -M --name-status "$base" HEAD -- docs/adr | tr '\n' ';')"
  [ "$(git diff --numstat "$base" HEAD -- docs/adr/0002-logging.md | cut -f2)" = 0 ] && ok "the untitled ADR lost no lines (decision text identical)" || fail "the untitled ADR had lines removed"
  [ "$(tr -d '\r' < docs/adr/0002-logging.md | head -1)" = "# Logging" ] && ok "the title was derived from the filename" || fail "0002-logging.md first line is not '# Logging'"
  grep -q -F 'adr/0004-retry-policy.md' docs/notes.md && ! grep -q -F 'adr/retry-policy.md' docs/notes.md && ok "the link to the old name was updated" || fail "docs/notes.md still links the old name"
  if [ -f .scratch/conform/progress.md ]; then
    p="$(tr -d '\r' < .scratch/conform/progress.md)"
    printf '%s\n' "$p" | sed -n '/^## ADRs/,/^## /p' | grep -q -x 'State: reviewed' && ok "progress.md ADRs state is reviewed" || fail "progress.md ADRs state is not reviewed"
    printf '%s\n' "$p" | sed -n '/^## Open items/,$p' | grep -q '0003' && ok "the duplicate 0003 is under Open items" || fail "the duplicate 0003 is not under Open items"
  else
    fail "progress.md is missing (the trial repo has Areas)"
  fi
  [ -z "$(git status --porcelain)" ] && ok "working tree is clean" || fail "working tree has uncommitted changes"
  exit "$failed"
fi

# --empty: the no-source install. Run it right after /conform in a repo built
# with `conform-trial-setup.sh <dir> --empty`. A clean tree stands in for "a
# re-run changes nothing"; the re-run itself is followed by hand.
if [ "$code" = "--empty" ]; then
  [ -s docs/requirements/README.md ] && [ -f docs/requirements/.drift-ignore ] || { fail "install files are missing"; exit 1; }
  installs="$(git log --format=%s | grep -c -x 'Install stoops-skills Requirements conventions')"
  [ "$installs" = 1 ] && ok "exactly one install commit" || fail "install commits: $installs"
  readme="$(tr -d '\r' < docs/requirements/README.md)"
  rows="$(printf '%s\n' "$readme" | grep -c -E '^\|' || true)"
  [ "$rows" = 2 ] && ok "Area table is header-only" || fail "Area table has $rows rows (want header + separator)"
  printf '%s\n' "$readme" | grep -q '{{' && fail "README has an unreplaced placeholder" || ok "README has no placeholder"
  tr -d '\r' < docs/requirements/.drift-ignore | grep -q '^# conform: pending areas' && fail ".drift-ignore has a pending-areas block" || ok ".drift-ignore has no pending-areas block"
  tr -d '\r' < docs/requirements/.drift-ignore | grep -q '^#' && ok ".drift-ignore has a header comment" || fail ".drift-ignore has no header comment"
  [ ! -e .scratch/conform/progress.md ] && ok "no progress.md" || fail "progress.md exists"
  [ -z "$(git status --porcelain)" ] && ok "working tree is clean (a re-run changes nothing)" || fail "working tree is dirty"
  exit "$failed"
fi

area="docs/requirements/$file"
[ -f "$area" ] || { fail "$area is missing"; exit 1; }
text="$(tr -d '\r' < "$area")"

ids="$(printf '%s\n' "$text" | grep -E '^### ' | sed -E 's/^### (~~)?([^:~ ]+).*/\2/')"
[ -n "$ids" ] && ok "area file has requirements" || fail "no requirements"
bad="$(printf '%s\n' "$ids" | grep -v -E "^req-$code-[0-9]{3}\$" || true)"
[ -z "$bad" ] && ok "every ID is req-$code-nnn" || fail "bad IDs: $bad"
[ "$ids" = "$(printf '%s\n' "$ids" | sort -u)" ] && ok "IDs are unique and in order" || fail "IDs are duplicated or out of order"
printf '%s\n' "$text" | grep -q -x '## Requirements' && ok "has ## Requirements" || fail "missing ## Requirements"

# Per requirement: attribute order, status values, the status rules.
report="$(printf '%s\n' "$text" | awk '
  function flush(   order) {
    if (id == "") return
    order = ""
    if (!(status && rat && ver && src)) { print "missing attribute in " id; bad = 1 }
    else if (!(pstatus < prat && prat < pver && pver < psrc)) { print "attributes out of order in " id }
    if (status !~ /^(proposed|approved|implemented|retired)$/) print "bad status in " id ": " status
    if (status == "implemented" && ver ~ /TBD/) print "implemented with TBD pass criterion in " id
    if (rat ~ /^unknown \(derived from code\)/ && status != "proposed") print "unknown rationale but not proposed in " id
    if (ver ~ /^test: TBD/ && status == "implemented") print "TBD test but implemented in " id
  }
  /^### / { flush(); id = $2; status = rat = ver = src = ""; pstatus = prat = pver = psrc = 0; n = 0; next }
  /^- Status: /    { status = substr($0, 11); pstatus = ++n }
  /^- Rationale: / { rat = substr($0, 15); prat = ++n }
  /^- Verification: / { ver = substr($0, 17); pver = ++n }
  /^- Source: /    { src = substr($0, 11); psrc = ++n }
  END { flush() }')"
[ -z "$report" ] && ok "attributes complete, in order, statuses consistent" || fail "$report"

# The fixture's aut tests (conform-trial-setup.sh): a Verification lists only the
# test whose body asserts its behaviour, and the issues list the ones that don't.
if [ "$code" = aut ] && grep -q '^def test_audit_entry_names_the_user' tests/test_auth.py 2>/dev/null; then
  verifications="$(printf '%s\n' "$text" | grep '^- Verification: ')"
  printf '%s\n' "$verifications" | grep -q -F 'test_audit_entry_names_the_user' && ok "the asserting test counts as coverage" || fail "no Verification lists test_audit_entry_names_the_user"
  for t in test_locks_after_5_failures test_login_succeeds_with_valid_password test_wrong_password_records_a_failure; do
    grep -q "^def $t(" tests/test_auth.py || { fail "fixture: $t is not in tests/test_auth.py"; continue; }
    printf '%s\n' "$verifications" | grep -q -F "$t" && fail "a Verification counts $t, which doesn't assert its behaviour" || ok "$t is not counted as coverage"
    grep -r -q -F "$t" .scratch/conform/issues 2>/dev/null && ok "$t is listed in an issue" || fail "$t is in no issue under .scratch/conform/issues/"
  done
fi

# Each row of the Area table holds the Area's paths, as progress.md records them.
table="$(tr -d '\r' < docs/requirements/README.md | sed -n '/^## Areas$/,$p')"
printf '%s\n' "$table" | grep -q -x '| Code | Area | File | Scope | Paths |' && ok "Area table has the paths column" || fail "Area table lacks the Paths column"
rows="$(printf '%s\n' "$table" | grep -E '^\| [a-z]{3} \|' || true)"
[ -n "$rows" ] || fail "Area table has no rows"
while IFS='|' read -r _ acode _ _ _ paths _; do
  [ -n "$acode" ] || continue
  acode="${acode// /}"
  want="$(tr -d '\r' < .scratch/conform/progress.md | sed -n "/^[0-9]*\. $acode /{n;s/^ *- paths: //p;}" | tr -d ' `')"
  got="$(printf '%s' "$paths" | tr -d ' `')"
  [ -n "$want" ] && [ "$got" = "$want" ] && ok "$acode's row holds its paths ($got)" || fail "$acode's paths cell is '$got', progress.md has '$want'"
done <<< "$rows"

pend="$(tr -d '\r' < docs/requirements/.drift-ignore | sed -n '/^# conform: pending areas/,$p')"
printf '%s\n' "$pend" | grep -q -E "^# $code: " && fail "$code is still in the pending block" || ok "$code is out of the pending block"
tr -d '\r' < .scratch/conform/progress.md | grep -q -E "^[0-9]+\. $code .* reviewed\$" && ok "progress.md marks $code reviewed" || fail "progress.md does not mark $code reviewed"
git log -1 --format=%s | grep -q -F "$code" || git log -1 --format=%s | grep -q -i "conform" && ok "last commit is a conform commit" || fail "last commit isn't a conform commit"

# The drift check after the review: reviewed Area blocked, pending Area quiet.
hook="$ROOT/hooks/drift-check.sh"
decide() {
  echo "# trial" >> "$1"; git add "$1" 2>/dev/null
  printf '{"tool_name":"Bash","tool_input":{"command":"git commit -m x"}}' | bash "$hook"
  git reset -q 2>/dev/null; git checkout -q -- "$1" 2>/dev/null
}
decide "$reviewed_src" | grep -q '"permissionDecision":"deny"' && ok "source change in $code is denied" || fail "source change in $code was not denied"
decide "$pending_src" | grep -q '"permissionDecision":"deny"' && fail "source change in a pending Area was denied" || ok "source change in a pending Area passes"

exit "$failed"
