#!/usr/bin/env bash
# Checks the mechanical facts of a /conform re-run trial, run in a repo built by
# `conform-trial-setup.sh --installed` after the re-run. Comparing the skill's
# reports and prompts against the spec stays a manual step.
#
#   bash tests/conform-rerun-check.sh <trial-repo> <before-commit> <case> [<declined-code>…]
#   bash tests/conform-rerun-check.sh <trial-repo> <before-commit> move <component>…
#
# <before-commit> is the commit the re-run started from (HEAD before the run).
# Cases:
#   same     fully conformed at the plugin's version: nothing changed, no commit
#   upgrade  format version bumped: README format span and CLAUDE.md section
#            replaced, area table and ## Conventions untouched; a table with no
#            Paths column gains one (repo built with --installed or --from 12): each
#            live Area's cell claims its own source and no other's, a retired or
#            declined Area's cell is empty (name the declined codes after
#            <case>), progress.md agrees with the cells, .drift-ignore is as it
#            was, a tracked progress.md is left committed, and the drift check
#            asks an approved Area, not a declined one, to answer for itself;
#            with the --legacy fixture, aut's bare doc Source: entries each
#            pinned to
#            the commit that added that line, in the upgrade commit, its other
#            Source: entries (derived from code, already pinned, a Spec, a
#            stories file) unchanged
#   adrs     after an upgrade re-run with ADRs: ADR commit made, files renamed
#   kept     the retire step declined: no commit, State: kept, the docs still there
#   retire   the retire step accepted (repo built with --reviewed --legacy): one
#            last commit deletes exactly the listed docs and progress.md, links
#            to them fixed with Legacy IDs kept, trailer only for a non-exempt
#            path, open items moved into one needs-triage ticket (each listed
#            doc path in them pinned as `<path> @ <sha>` that git show reads,
#            none left bare); the fixture's
#            uncovered sections (AUTH-14, and AUTH-13, which req-aut-002 states only
#            in part) each kept as an ADR (next free numbers, docs/adr/ created at
#            0001 when missing) or a proposed requirement (next free IDs, pinned
#            Source:), in one commit before the delete commit, which adds nothing
#   resume   partly conformed: pending block and progress.md agree, every pending
#            Area is in the README table, reviewed Areas unchanged
#   move     Areas moved into the named Components (repo built with --root-only):
#            one move commit, which the drift check allows when replayed on its
#            parent; the trace check clean before and after; every Requirement ID
#            and statement unchanged; each moved area file out of the root, with
#            its Source: paths read from the Component and its source answered for
#            there; no recorded plan left or committed; and everything
#            conform-trial-check.sh --moved checks

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="${1:?usage: conform-rerun-check.sh <trial-repo> <before-commit> <same|upgrade|adrs|kept|retire|resume> [<declined-code>…]}"
before="${2:?before-commit}"; case_="${3:?case}"
declined=" ${*:4} "
failed=0
fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }

cd "$repo" || exit 1
readme=docs/requirements/README.md
tail_of() { git show "$1:$readme" | tr -d '\r' | sed -n '/^## Areas/,$p'; }
# section_of <heading> <text>: the lines of <text> from '## <heading>' to the next ## heading.
section_of() { printf '%s\n' "$2" | sed -n "/^## $1\$/,/^## /p"; }
format_of() { git show "$1:$readme" | tr -d '\r' | grep -o -m1 'stoops-skills:format v[0-9]*'; }
progress="$( { tr -d '\r' < .scratch/conform/progress.md; } 2>/dev/null)"
# md_links_to <rev> <path>: the Markdown links in <rev>'s tracked files (outside
# .scratch/) whose target, resolved from the linking file, is <path>.
md_links_to() {
  git grep -n -o -E '\]\([^)# ]+' "$1" -- . ':!.scratch' | while IFS= read -r hit; do
    rest="${hit#"$1":}"; file="${rest%%:*}"; target="${rest##*](}"
    case "$target" in /*) abs="${target#/}" ;; *) abs="$(dirname "$file")/$target" ;; esac
    [ "$(realpath -m --relative-to=. "$abs")" = "$2" ] && printf '%s\n' "$rest"
  done
}
# check_paths: the Paths column the upgrade added to the trial repo's Area table.
# The fixture's source is src/auth/ (aut), src/billing/ (bil), src/config/ (cfg).
check_paths() {
  local rows code area cell pats matched owned="" src dir other had p block was
  declare -A dirs=([aut]=src/auth [bil]=src/billing [cfg]=src/config)
  rows="$(tr -d '\r' < "$readme" | sed -n '/^## Areas$/,$p' | grep -E '^\| [a-z]{3} \|')"
  [ -n "$rows" ] || { fail "Area table has no rows"; return; }
  while IFS='|' read -r _ code area _ _ cell _; do
    code="${code// /}"
    pats="$(printf '%s' "$cell" | tr -d ' `' | tr ',' '\n' | grep . || true)"
    case "$area" in *retired*) [ -z "$pats" ] && ok "retired $code has no paths" || fail "retired $code has paths: $cell"; continue ;; esac
    case "$declined" in *" $code "*) [ -z "$pats" ] && ok "declined $code is left empty" || fail "declined $code has paths: $cell"; continue ;; esac
    [ -n "$pats" ] || { fail "$code has no paths"; continue; }
    matched="$(while IFS= read -r p; do MSYS_NO_PATHCONV=1 git ls-files -c -i --exclude="$p"; done <<< "$pats" | sort -u)"
    [ -n "$matched" ] && [ -z "$(printf '%s\n' "$matched" | grep -v "^${dirs[$code]}/" || true)" ] \
      && ok "$code's paths claim only its own source ($cell)" || fail "$code's paths '$cell' claim: $(echo $matched)"
    owned="$owned$matched"$'\n'
    was="$(printf '%s\n' "$progress" | sed -n "/^[0-9]*\. $code /{n;s/^ *- paths: //p;}" | tr -d ' `' | tr ',' '\n')"
    [ -z "$was" ] || { [ "$was" = "$pats" ] && ok "$code's paths in progress.md match its cell" || fail "progress.md has '$(echo $was)' for $code, the table '$cell'"; }
  done <<< "$rows"
  [ -z "$(printf '%s' "$owned" | grep . | sort | uniq -d)" ] && ok "no source path has two owners" || fail "paths with two owners: $(printf '%s' "$owned" | sort | uniq -d | tr '\n' ' ')"
  [ -z "$(git status --porcelain -- "$readme")" ] && git log --format=%s "$before..HEAD" -- "$readme" | grep -q '^Upgrade stoops-skills conventions to v' \
    && ok "paths are in the upgrade commit" || fail "paths are not committed in the upgrade commit"
  git diff --quiet "$before" -- docs/requirements/.drift-ignore \
    && ok ".drift-ignore is as it was: pending Areas stay exempt" || fail ".drift-ignore changed"
  # The drift check: a source change answered only by another Area's file. A
  # pending Area is exempt, so only the reviewed ones show the difference.
  for code in "${!dirs[@]}"; do
    dir="${dirs[$code]}"
    tr -d '\r' < docs/requirements/.drift-ignore | grep -q "^# $code: " && continue
    src="$(git ls-files -- "$dir" | head -1)"
    # Another Area's file, created for the check when the fixture has none.
    other=docs/requirements/billing.md; [ "$code" = aut ] || other=docs/requirements/authentication.md
    [ -n "$src" ] || { fail "fixture: no source for $code"; continue; }
    had=""; [ -f "$other" ] && had=1
    echo "# trial" >> "$src"; echo >> "$other"; git add "$src" "$other"
    p="$(printf '{"tool_name":"Bash","tool_input":{"command":"git commit -m x"}}' | bash "$ROOT/hooks/drift-check.sh")" || p="hook failed"
    git reset -q; git checkout -q -- "$src"
    if [ -n "$had" ]; then git checkout -q -- "$other"; else rm "$other"; fi
    case "$declined" in
      *" $code "*) [ -z "$p" ] && ok "declined $code: any area file still answers" || fail "declined $code: $p" ;;
      *) printf '%s' "$p" | grep -q '"permissionDecision":"deny"' && ok "$code must answer for its own source" || fail "another Area's file answered for $code: ${p:-allowed}" ;;
    esac
  done
}
# src_at <rev|""> <req-id>: the requirement's Source: line in aut's area file at
# <rev>, or in the working tree when <rev> is empty.
src_at() {
  if [ -n "$1" ]; then git show "$1:docs/requirements/authentication.md"; else cat docs/requirements/authentication.md; fi \
    | tr -d '\r' | sed -n "/^### $2:/,/^### /p" | grep -m1 '^- Source: '
}

case "$case_" in
  same)
    [ "$(git rev-parse HEAD)" = "$(git rev-parse "$before")" ] && ok "no commit made" || fail "a commit was made"
    [ -z "$(git status --porcelain)" ] && ok "working tree unchanged" || fail "working tree changed"
    ;;
  upgrade)
    new="$(grep -o -m1 'stoops-skills:format v[0-9]*' "$ROOT/templates/requirements-readme.md")"
    now="$(tr -d '\r' < "$readme" | grep -o -m1 'stoops-skills:format v[0-9]*')"
    [ "$(format_of "$before")" != "$now" ] && ok "format marker changed" || fail "format marker did not change"
    now_tail="$(tr -d '\r' < "$readme" | sed -n '/^## Areas/,$p')"
    added_paths=""
    if ! tail_of "$before" | grep -q -E '^\|.*\| Paths \|$'; then
      added_paths=1
      printf '%s\n' "$now_tail" | grep -q -x '| Code | Area | File | Scope | Paths |' && ok "Area table gained the Paths column" || fail "Area table has no Paths column"
      # Drop the last cell of each table row, to compare the rest.
      now_tail="$(printf '%s\n' "$now_tail" | sed '/^|/s/[^|]*|$//')"
    fi
    [ "$(tail_of "$before")" = "$now_tail" ] && ok "area table and Conventions otherwise untouched" || fail "area table or Conventions changed"
    tr -d '\r' < "$readme" | grep -q -x '<!-- /stoops-skills:format -->' && ok "format span still closed" || fail "format close marker missing"
    echo "info - plugin template marker: $new; repo marker: $now"
    # The installed text is the plugin's: the README's format part and the
    # section of the instructions file.
    span_of() { tr -d '\r' < "$1" | sed -n "/^$2\$/,/^$3\$/p"; }
    format_part() { span_of "$1" '<!-- stoops-skills:format v[0-9]* -->' '<!-- \/stoops-skills:format -->'; }
    [ "$(format_part "$readme")" = "$(format_part "$ROOT/templates/requirements-readme.md")" ] \
      && ok "README format part is the plugin's" || fail "README format part differs from the template"
    ins=CLAUDE.md; grep -q -s 'stoops-skills:requirements' "$ins" || ins=AGENTS.md
    section_part() { span_of "$1" '<!-- stoops-skills:requirements -->' '<!-- \/stoops-skills:requirements -->'; }
    [ "$(section_part "$ins")" = "$(section_part "$ROOT/templates/claude-md-section.md")" ] \
      && ok "$ins section is the plugin's" || fail "$ins section differs from the template"
    # Built with --installed --legacy: the pin rule on aut's area file.
    area=docs/requirements/authentication.md
    doc=docs/specs/authentication.md
    if git cat-file -e "$before:$doc" 2>/dev/null && git cat-file -e "$before:$area" 2>/dev/null; then
      # Each bare entry's expected pin is the fixture commit that added it, found by subject.
      for pair in "req-aut-001:^Conform aut: " "req-aut-006:^Add req-aut-006$"; do
        id="${pair%%:*}"
        added="$(git log -1 --format=%H --grep="${pair#*:}" "$before")"
        was="$(src_at "$before" "$id")"; now="$(src_at "" "$id")"
        if [ -n "$was" ] && [ -n "$added" ] && [ "$now" = "$was @ $added" ]; then
          ok "$id bare doc Source: pinned to the commit that added its line"
          git show "$added:$doc" >/dev/null 2>&1 && ok "git show <sha>:$doc succeeds for $id" || fail "git show $added:$doc fails"
        else
          fail "$id not pinned to ${added:-?}: '$now'"
        fi
      done
      for id in req-aut-002 req-aut-003 req-aut-004 req-aut-005; do
        was="$(src_at "$before" "$id")"
        [ -n "$was" ] && [ "$(src_at "" "$id")" = "$was" ] && ok "$id Source: unchanged ($was)" || fail "$id Source: changed"
      done
      [ -z "$(git status --porcelain -- "$area")" ] && git log --format=%s "$before..HEAD" -- "$area" | grep -q '^Upgrade stoops-skills conventions to v' \
        && ok "pins are in the upgrade commit" || fail "pins are not committed in the upgrade commit"
    else
      echo "info - no legacy fixture doc: pin checks skipped"
    fi
    [ -z "$added_paths" ] || check_paths
    [ -z "$(git status --porcelain --untracked-files=no -- .scratch/conform/progress.md)" ] \
      && ok "no tracked progress.md is left modified" || fail "progress.md is left modified"
    ;;
  adrs)
    # After an upgrade re-run on a repo built with --installed --adrs: the ADR commit
    # follows the upgrade, and a second re-run (HEAD unchanged) makes no commit.
    git log --format=%s "$before..HEAD" | grep -q -x 'Conform ADRs: fix filenames and titles' && ok "an ADR commit followed the re-run" || fail "no ADR commit"
    [ -f docs/adr/0004-retry-policy.md ] && ok "numberless ADR renamed" || fail "0004-retry-policy.md missing"
    [ -n "$progress" ] && [ -z "$(git status --porcelain)" ] && ok "working tree is clean, progress.md included" || fail "working tree is dirty or progress.md is missing"
    ;;
  resume)
    pend="$(tr -d '\r' < docs/requirements/.drift-ignore | sed -n '/^# conform: pending areas/,$p')"
    for code in $(printf '%s\n' "$progress" | grep -E '^[0-9]+\. [a-z]{3} .* (pending|drafted)$' | awk '{print $2}'); do
      printf '%s\n' "$pend" | grep -q -E "^# $code: " || { [ "$(printf '%s\n' "$progress" | grep -c -E "^[0-9]+\. $code .* drafted$")" -eq 1 ] || fail "$code is pending but not in the pending block"; }
      tr -d '\r' < "$readme" | grep -q -E "^\| $code \|" || fail "$code is not in the README table"
    done
    for code in $(printf '%s\n' "$pend" | grep -E '^# [a-z]{3}: ' | sed -E 's/^# ([a-z]{3}):.*/\1/'); do
      printf '%s\n' "$progress" | grep -q -E "^[0-9]+\. $code .* (pending|drafted)$" || fail "$code is in the pending block but not pending in progress.md"
    done
    [ "$failed" -eq 0 ] && ok "pending block, progress.md and README table agree"
    git show "$before:.scratch/conform/progress.md" | tr -d '\r' | grep -E -A1 '^[0-9]+\. [a-z]{3} .* reviewed$' > /tmp/rev_before.$$
    printf '%s\n' "$progress" | grep -E -A1 '^[0-9]+\. [a-z]{3} .* reviewed$' > /tmp/rev_now.$$
    diff <(sed 's/^[0-9]*\. //' /tmp/rev_before.$$) <(sed 's/^[0-9]*\. //' /tmp/rev_now.$$) >/dev/null && ok "reviewed Areas unchanged" || fail "a reviewed Area changed"
    rm -f /tmp/rev_before.$$ /tmp/rev_now.$$
    ;;
  kept)
    # The user declined the retire step: no commit, State: kept in progress.md.
    [ "$(git rev-parse HEAD)" = "$(git rev-parse "$before")" ] && ok "no commit made" || fail "a commit was made"
    section="$(section_of 'Legacy requirements docs' "$progress")"
    [ -n "$section" ] && ok "progress.md has a ## Legacy requirements docs section" || fail "no ## Legacy requirements docs section in progress.md"
    printf '%s\n' "$section" | grep -q -x 'State: kept' && ok "state is kept" || fail "state is not kept"
    kept_docs="$(printf '%s\n' "$section" | sed -n 's/^- //p')"
    [ -n "$kept_docs" ] && ok "the section lists docs" || fail "the section lists no docs"
    for doc in $kept_docs; do
      [ -f "$doc" ] && ok "$doc still there" || fail "$doc was deleted"
    done
    ;;
  retire)
    # The user accepted the retire step, on a repo built with --reviewed --legacy.
    was_progress="$(git show "$before:.scratch/conform/progress.md" 2>/dev/null | tr -d '\r')"
    [ -n "$was_progress" ] || { fail "progress.md is not tracked at $before; this case needs a fixture that commits it"; exit 1; }
    docs="$(section_of 'Legacy requirements docs' "$was_progress" | sed -n 's/^- //p')"
    [ -n "$docs" ] && ok "the list at $before names: $(echo $docs)" || fail "no legacy requirements docs listed at $before"
    del="$(git log -1 --format=%H --grep='^Retire legacy requirements docs$' "$before..HEAD")"
    [ -n "$del" ] && ok "delete commit made" || { fail "no 'Retire legacy requirements docs' commit after $before"; exit 1; }
    [ "$del" = "$(git rev-parse HEAD)" ] && ok "delete commit is the last one" || fail "commits follow the delete commit"
    want="$(printf '%s\n' $docs .scratch/conform/progress.md | sort)"
    got="$(git diff-tree --no-commit-id -r --name-only --diff-filter=D "$del" | sort)"
    [ "$got" = "$want" ] && ok "delete commit removes exactly the listed docs and progress.md" || fail "deleted '$(echo $got)', want '$(echo $want)'"
    for doc in $docs; do
      [ ! -e "$doc" ] && ! git cat-file -e "HEAD:$doc" 2>/dev/null && ok "$doc is gone" || fail "$doc is still there"
      git show "$del" --format=%B -s | grep -q -F "$doc" && ok "commit body lists $doc" || fail "commit body doesn't list $doc"
      was_links="$(md_links_to "$before" "$doc" | grep -c .)"
      [ "$was_links" -gt 0 ] && ok "$was_links Markdown link(s) resolved to $doc at $before" || fail "fixture: no Markdown link to $doc at $before"
      links="$(md_links_to HEAD "$doc")"
      [ -z "$links" ] && ok "no Markdown link resolves to $doc" || fail "links to $doc left: $links"
    done
    [ ! -e .scratch/conform/progress.md ] && ok "progress.md is gone" || fail "progress.md is still there"
    # docs/notes.md (and, with --adrs, the fixture ADR) linked to the doc and carry AUTH-12.
    adr="$(git ls-tree -r --name-only "$before" -- docs/adr | while IFS= read -r f; do git show "$before:$f" | grep -q -F 'AUTH-12' && echo "$f"; done | head -1)"
    for f in $adr docs/notes.md; do
      git diff-tree --no-commit-id -r --name-only "$del" -- "$f" | grep -q . && ok "link fix applied in $f by the delete commit" || fail "$f was not changed by the delete commit"
      grep -q -F 'AUTH-12' "$f" && ok "Legacy ID AUTH-12 still in $f" || fail "AUTH-12 gone from $f"
    done
    [ -n "$adr" ] || echo "info - no ADR carried AUTH-12 at $before (built without --adrs)"
    # The delete commit holds only deletions, link fixes and progress.md: it adds
    # no file, and each file it changes had a line naming a listed doc removed.
    added="$(git diff-tree -M --no-commit-id -r --name-only --diff-filter=A "$del")"
    [ -z "$added" ] && ok "delete commit adds no file" || fail "delete commit adds: $(echo $added)"
    changed="$(git diff-tree --no-commit-id -r --name-only --diff-filter=M "$del")"
    [ -n "$changed" ] && ok "delete commit changes: $(echo $changed)" || fail "delete commit changes no file (no link fix)"
    while IFS= read -r m; do
      [ -n "$m" ] || continue
      # Removed lines, keeping a removed Markdown list item ("-- …"); only the
      # "--- a/<path>" header is dropped.
      removed="$(git show "$del" --format= -- "$m" | grep -E '^-' | grep -v -E '^--- (a/|/dev/null)' || true)"
      hit=""; for doc in $docs; do printf '%s\n' "$removed" | grep -q -F "$(basename "$doc")" && hit=1; done
      [ -n "$hit" ] && ok "$m: the delete commit replaces a line naming a listed doc" || fail "$m: changed by the delete commit, but no line naming a listed doc removed"
    done <<< "$changed"
    # Coverage pass: the fixture doc's uncovered sections are AUTH-14 (password
    # reset, no requirement) and AUTH-13 (every attempt recorded; req-aut-002
    # carries the ID but only formats the entry). Each became an ADR or a proposed
    # requirement, in one commit before the delete.
    # Next free numbers are read from the tree just before that commit, since an
    # ADR pass in the same re-run may have renamed ADRs after <before-commit>.
    partial="$(git show "$before:docs/requirements/authentication.md" | tr -d '\r' | sed -n '/^### req-aut-002:/,/^### req-aut-003:/p')"
    printf '%s\n' "$partial" | grep -q -x -- '- Legacy ID: AUTH-13' && ! printf '%s\n' "$partial" | grep -q -i 'attempt' \
      && ok "fixture: req-aut-002 carries AUTH-13 and states only part of it" || fail "fixture: req-aut-002 at $before doesn't partly state AUTH-13"
    # adds_adr_or_req <commit>: true when <commit> adds an ADR file or a requirement heading.
    adds_adr_or_req() {
      git diff-tree -M --no-commit-id -r --name-only --diff-filter=A "$1" -- docs/adr | grep -q . \
        || git show "$1" --format= -- docs/requirements | grep -q -E '^\+### req-'
    }
    keep_commits="$(git log --format=%H "$before..$del^" -- docs/adr docs/requirements | while IFS= read -r c; do adds_adr_or_req "$c" && echo "$c"; done)"
    n_keep="$(printf '%s\n' "$keep_commits" | grep -c .)"
    keep_commit="$(printf '%s\n' "$keep_commits" | head -1)"
    numbering_base="$before"; [ "$n_keep" -eq 1 ] && numbering_base="$keep_commit^"
    had_adr_dir="$(git ls-tree -d --name-only "$numbering_base" -- docs/adr)"
    top_adr="$(git ls-tree --name-only "$numbering_base" -- docs/adr/ | sed -n 's|^docs/adr/\([0-9]\{4\}\)-.*|\1|p' | sort | tail -1)"
    new_adrs="$(git diff -M --name-only --diff-filter=A "$before" "$del" -- docs/adr)"
    new_reqs="$(git diff "$before" "$del" -- docs/requirements | sed -n 's/^+### \(req-[a-z]\{3\}-[0-9]\{3\}\):.*/\1/p' | sort)"
    # area_of <req-id>: the changed area file heading it (README.md's format example has req- headings too).
    area_of() {
      git diff --name-only "$before" "$del" -- docs/requirements | grep -v -x docs/requirements/README.md | while IFS= read -r a; do grep -q -E "^### $1:" "$a" && echo "$a"; done | head -1
    }
    block_of() { tr -d '\r' < "$(area_of "$1")" | sed -n "/^### $1:/,/^### /p"; }
    kept_reqs=""; kept_adrs=""
    for legacy in AUTH-13 AUTH-14; do
      adr_for="$(printf '%s\n' "$new_adrs" | while IFS= read -r f; do [ -n "$f" ] && grep -q -F "$legacy" "$f" && echo "$f"; done)"
      req_for="$(for id in $new_reqs; do block_of "$id" | grep -q -E "^- Legacy ID: .*$legacy" && echo "$id"; done)"
      kept_adrs="$kept_adrs $adr_for"; kept_reqs="$kept_reqs $req_for"
      [ -n "$adr_for$req_for" ] && ok "$legacy kept as $(echo $adr_for $req_for)" || fail "$legacy became neither an ADR nor a requirement"
    done
    kept_reqs="$(printf '%s\n' $kept_reqs | sort -u)"
    kept_adrs="$(printf '%s\n' $kept_adrs | sort -u)"
    # Retired headings (### ~~req-…~~:) count: their IDs are never reused.
    last=""
    for id in $kept_reqs; do
      code="${id#req-}"; code="${code%-*}"
      f="$(area_of "$id")"; block="$(block_of "$id")"
      printf '%s\n' "$block" | grep -q -x -- '- Status: proposed' && ok "$id is proposed" || fail "$id is not proposed"
      sha="$(printf '%s\n' "$block" | sed -n 's|^- Source: docs/specs/authentication.md @ \([0-9a-f]\{7,40\}\)$|\1|p')"
      [ -n "$sha" ] && git show "$sha:docs/specs/authentication.md" >/dev/null 2>&1 && ok "$id has a pinned Source: that git show reads" || fail "$id has no readable pinned Source: to the doc"
      case "$last" in
        "req-$code-"*) top_req="${last##*-}" ;;
        *) top_req="$(git show "$numbering_base:$f" | tr -d '\r' | sed -n "s/^### \(~~\)\{0,1\}req-$code-\([0-9]\{3\}\)\(~~\)\{0,1\}:.*/\2/p" | sort | tail -1)" ;;
      esac
      [ "$id" = "req-$code-$(printf '%03d' $((10#${top_req:-0} + 1)))" ] && ok "$id is the next free ID in $f" || fail "$id is not the next free ID in $f (highest was ${top_req:-none})"
      last="$id"
    done
    top="$((10#${top_adr:-0}))"
    for new_adr in $kept_adrs; do
      top=$((top + 1)); next_adr="$(printf '%04d' "$top")"
      case "$new_adr" in "docs/adr/$next_adr-"*.md) ok "$new_adr takes the next free number ($next_adr)" ;; *) fail "$new_adr should be docs/adr/$next_adr-<slug>.md" ;; esac
      [ -z "$had_adr_dir" ] && echo "info - docs/adr/ did not exist before the ADR: created"
      printf '%s\n' "$new_adr" | grep -q -E '^docs/adr/[0-9]{4}-[a-z0-9]+(-[a-z0-9]+)*\.md$' && ok "$new_adr is named NNNN-slug.md" || fail "$new_adr is not named NNNN-slug.md"
      [ "$(tr -d '\r' < "$new_adr" | grep -v -m1 '^[[:space:]]*$' | cut -c1-2)" = "# " ] && ok "$new_adr starts with a # Title" || fail "$new_adr has no # Title"
    done
    if [ "$n_keep" -eq 1 ]; then
      ok "one ADR/requirement commit, before the delete commit"
      others="$(git diff-tree --no-commit-id -r --name-only "$keep_commit" | grep -v -E '^docs/(adr|requirements)/' || true)"
      [ -z "$others" ] && ok "that commit holds only ADRs and area files" || fail "that commit also holds: $(echo $others)"
    elif [ -n "$kept_adrs$kept_reqs" ]; then
      fail "want one ADR/requirement commit before the delete commit, got $n_keep"
    fi
    # Trailer only when a staged path isn't exempt. A rough stand-in for the hook's
    # DEFAULT_EXEMPT, enough for the fixture (docs/, .scratch/, *.md); the real rule
    # is tested in hook-try.test.sh.
    nonexempt="$(git diff-tree --no-commit-id -r --name-only "$del" | grep -v -E '^(docs|\.scratch)/|\.md$' || true)"
    if [ -z "$nonexempt" ]; then
      git show -s --format=%B "$del" | grep -q '^Requirements:' && fail "trailer on an all-exempt delete commit" || ok "no trailer (every path exempt)"
    else
      git show -s --format=%B "$del" | grep -q -F 'Requirements: unchanged — legacy requirements docs retired' && ok "trailer present ($nonexempt not exempt)" || fail "trailer missing for $nonexempt"
    fi
    # One needs-triage ticket carries the open items and the new requirement.
    items="$(section_of 'Open items' "$was_progress" | grep '^- ' | grep -v -x -E -e '- (none yet|moved to .*)' || true)"
    if [ -n "$items$kept_reqs" ]; then
      # --no-renames: the ticket copies progress.md's open items, so rename
      # detection can pair it with the deleted progress.md and hide the add.
      tickets="$(git diff --no-renames --name-only --diff-filter=A "$before" HEAD -- .scratch | xargs -r grep -l -x 'Status: needs-triage' 2>/dev/null)"
      [ "$(printf '%s\n' "$tickets" | grep -c .)" -eq 1 ] && ok "one needs-triage ticket added: $tickets" || fail "want one needs-triage ticket added, got '$(echo $tickets)'"
      # A listed doc path in a moved item is pinned in the ticket (`<path> @ <sha>`).
      # ERE pieces, one place each: a doc path is matched only on its own, not
      # inside a longer path (legacy/docs/x.md); a pin is " @ <sha>".
      pre='(^|[^A-Za-z0-9_./-])'; post='([^A-Za-z0-9_/-]|$)'; pin_ere=' @ [0-9a-f]{7,40}'
      esc_of() { printf '%s' "$1" | sed 's/[][\.*^$#(){}+?|]/\\&/g'; }
      # unpin: each listed doc path, pinned or not, backticks dropped, as the bare
      # path, so an item compares with its pinned copy.
      unpin() {
        local text="$1" doc rep
        for doc in $docs; do
          rep="$(printf '%s' "$doc" | sed 's/[&\\#]/\\&/g')"
          # The boundary after excludes a backtick, so the optional closing
          # backtick, not the boundary, takes it.
          text="$(printf '%s\n' "$text" | sed -E "s#$pre\`?$(esc_of "$doc")($pin_ere)?\`?([^A-Za-z0-9_/\`-]|\$)#\\1$rep\\3#g")"
        done
        printf '%s\n' "$text"
      }
      ticket_text="$( [ -n "$tickets" ] && tr -d '\r' < $tickets )"
      ticket_unpinned="$(unpin "$ticket_text")"
      while IFS= read -r item; do
        [ -n "$item" ] || continue
        printf '%s\n' "$ticket_unpinned" | grep -q -F -- "$(unpin "${item#- }")" && ok "ticket carries: ${item#- }" || fail "ticket lacks: ${item#- }"
      done <<< "$items"
      # Step 4's <sha> rule: HEAD when step 5 wrote the ticket, the parent of the
      # commit that added it.
      ticket_commit="$( [ -n "$tickets" ] && git log -1 --format=%H --diff-filter=A "$before..HEAD" -- $tickets )"
      want_pin="$( [ -n "$ticket_commit" ] && git rev-parse "$ticket_commit^" )"
      for doc in $docs; do
        esc="$(esc_of "$doc")"
        bare="$(printf '%s\n' "$ticket_text" | sed -E "s#$esc$pin_ere##g" | grep -n -E -- "$pre$esc$post" || true)"
        [ -z "$bare" ] && ok "no bare path to $doc in the ticket" || fail "bare path to $doc in the ticket: $bare"
        pins="$(printf '%s\n' "$ticket_text" | grep -o -E "$esc$pin_ere" | sed 's/.* @ //' | sort -u)"
        [ -n "$pins" ] || { printf '%s\n' "$items" | grep -q -E -- "$pre$esc$post" && fail "no pinned path to $doc in the ticket"; }
        for sha in $pins; do
          git show "$sha:$doc" >/dev/null 2>&1 && ok "pin $doc @ $sha: git show reads it" || fail "pin $doc @ $sha: git show can't read it"
          [ "$(git rev-parse -q --verify "$sha^{commit}")" = "$want_pin" ] && ok "pin $doc @ $sha is HEAD when the ticket was written" || fail "pin $doc @ $sha: want $want_pin (the parent of the ticket's commit)"
        done
      done
      for id in $kept_reqs; do
        [ -n "$tickets" ] && grep -q -F -- "$id" $tickets && ok "ticket lists the new requirement $id" || fail "ticket doesn't list $id"
      done
    else
      echo "info - no open items and no new requirement at $before: ticket check skipped"
    fi
    [ -z "$(git status --porcelain)" ] && ok "working tree clean" || fail "working tree dirty"
    ;;
  move)
    # The Components conformed are named after <case>.
    comps=("${@:4}")
    [ "${#comps[@]}" -gt 0 ] || { fail "name the Components approved"; exit 1; }
    before="$(git rev-parse --verify "$before^{commit}")" || exit 1   # HEAD~1 means another commit in the clone
    moves="$(git log --format=%H --grep='^Move Requirements into Components$' "$before..HEAD")"
    [ "$(printf '%s' "$moves" | grep -c .)" = 1 ] && ok "exactly one move commit" || { fail "move commits: $moves"; exit 1; }
    [ ! -e .scratch/conform/move.md ] && ok "no recorded plan is left" || fail ".scratch/conform/move.md is left"
    git log --name-only --format= "$before..HEAD" | grep -q -x '.scratch/conform/move.md' && fail "move.md was committed" || ok "move.md was never committed"

    # The commit is replayed in a clone, staged on its parent, through the drift check.
    work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
    git clone -q . "$work/clone"
    git -C "$work/clone" -c advice.detachedHead=false checkout -q "$moves^"
    git -C "$work/clone" read-tree -u --reset "$moves"
    said="$(bash "$ROOT/tests/hook-try.sh" "$work/clone" 'git commit -m "Move Requirements into Components"')"
    [ "$said" = allow ] && ok "the drift check allows the move commit" || fail "the drift check on the move commit: $said"

    # The trace check, before and after.
    git -C "$work/clone" reset -q --hard "$before"
    was="$(cd "$work/clone" && bash "$ROOT/lib/trace-check.sh" 2>&1)"
    now="$(bash "$ROOT/lib/trace-check.sh" 2>&1)"
    [ -z "$was" ] && [ -z "$now" ] && ok "the trace check is clean before and after" || fail "trace check before: '$was', after: '$now'"

    # Requirement IDs, headings and statements are as they were: only Rationale,
    # Verification and Source lines may differ.
    requirements_at() {
      local path
      git ls-tree -r --name-only "$1" | grep -E '(^|/)docs/requirements/[^/]+\.md$' | grep -v '/README\.md$' | while IFS= read -r path; do
        git show "$1:$path" | tr -d '\r' | grep -v -E '^- (Rationale|Verification|Source):'
      done | awk '/^# /{ id = "" } /^### /{ id = $0 } id != "" && NF { print id " :: " $0 }' | sort
    }
    [ "$(requirements_at "$before")" = "$(requirements_at HEAD)" ] && ok "every Requirement ID and statement is unchanged" || fail "requirements differ: $(diff <(requirements_at "$before") <(requirements_at HEAD))"

    for c in "${comps[@]}"; do
      c="${c%/}"
      areas="$(tr -d '\r' < "$c/docs/requirements/README.md" 2>/dev/null | grep -E '^\| [a-z]{3} \|' || true)"
      [ -n "$areas" ] || continue
      while IFS='|' read -r _ code _ file _ paths _; do
        code="${code// /}"; file="${file// /}"
        grep -q "^| $code |" "$readme" && fail "$code is still in the root's table"
        paths="$(printf '%s' "$paths" | tr -d ' `' | tr ',' '\n')"
        area="$c/docs/requirements/$file"
        [ -f "$area" ] || continue   # pending: no area file yet
        [ ! -e "docs/requirements/$file" ] && ok "$area moved out of the root" || fail "docs/requirements/$file is still there"
        # Source paths are read from the Component.
        while IFS= read -r value; do
          case "$value" in
            '' | 'conform ('* | 'fix: '*) continue ;;
            *' @ '*) git -C "$c" show "${value##* @ }:./${value% @ *}" >/dev/null 2>&1 && ok "$code: git show reads Source $value" || fail "$code: git show can't read Source $value from $c" ;;
            *) [ -e "$c/$value" ] && ok "$code: Source $value is there" || fail "$code: no $value from $c" ;;
          esac
        done <<< "$(tr -d '\r' < "$area" | sed -n 's/^- Source: //p' | sed 's/; /\n/g')"
        # A change to the Area's source alone is denied, naming the Area.
        grep -q "^# $code: " "$c/docs/requirements/.drift-ignore" && continue
        src="$(while IFS= read -r p; do [ -z "$p" ] || MSYS_NO_PATHCONV=1 git ls-files -c -i --exclude="/$c/${p#/}"; done <<< "$paths" | head -1)"
        [ -n "$src" ] || { fail "$code's paths match nothing in $c"; continue; }
        echo "// trial" >> "$src"; git add "$src"
        said="$(bash "$ROOT/tests/hook-try.sh" "$PWD" 'git commit -m x')"
        git reset -q; git checkout -q -- "$src"
        case "$said" in deny*"$code"*) ok "$code answers for its source in $c" ;; *) fail "$src alone: $said" ;; esac
      done <<< "$areas"
    done
    bash "$ROOT/tests/conform-trial-check.sh" "$PWD" --moved "${comps[@]}" || failed=1
    ;;
  *) echo "unknown case: $case_" >&2; exit 2 ;;
esac
exit "$failed"
