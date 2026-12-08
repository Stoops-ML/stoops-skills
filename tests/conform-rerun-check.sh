#!/usr/bin/env bash
# Checks the mechanical facts of a /conform re-run trial, run in a repo built by
# `conform-trial-setup.sh --installed` after the re-run. Comparing the skill's
# reports and prompts against the spec stays a manual step.
#
#   bash tests/conform-rerun-check.sh <trial-repo> <before-commit> <case>
#
# <before-commit> is the commit the re-run started from (HEAD before the run).
# Cases:
#   same     fully conformed at the plugin's version: nothing changed, no commit
#   upgrade  format version bumped: README format span and CLAUDE.md section
#            replaced, area table and ## Conventions untouched; with the
#            --legacy fixture, aut's bare doc Source: entries each pinned to
#            the commit that added that line, in the upgrade commit, its other
#            Source: entries (derived from code, already pinned, a Spec, a
#            stories file) unchanged
#   adrs     after an upgrade re-run with ADRs: ADR commit made, files renamed
#   resume   partly conformed: pending block and progress.md agree, every pending
#            Area is in the README table, reviewed Areas unchanged

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="${1:?usage: conform-rerun-check.sh <trial-repo> <before-commit> <same|upgrade|resume>}"
before="${2:?before-commit}"; case_="${3:?case}"
failed=0
fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }

cd "$repo" || exit 1
readme=docs/requirements/README.md
tail_of() { git show "$1:$readme" | tr -d '\r' | sed -n '/^## Areas/,$p'; }
format_of() { git show "$1:$readme" | tr -d '\r' | grep -o -m1 'stoops-skills:format v[0-9]*'; }
progress="$(tr -d '\r' < .scratch/conform/progress.md 2>/dev/null)"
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
    [ "$(tail_of "$before")" = "$(tr -d '\r' < "$readme" | sed -n '/^## Areas/,$p')" ] && ok "area table and Conventions untouched" || fail "area table or Conventions changed"
    tr -d '\r' < "$readme" | grep -q -x '<!-- /stoops-skills:format -->' && ok "format span still closed" || fail "format close marker missing"
    echo "info - plugin template marker: $new; repo marker: $now"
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
    ;;
  adrs)
    # After an upgrade re-run on a repo built with --installed --adrs: the ADR commit
    # follows the upgrade, and a second re-run (HEAD unchanged) makes no commit.
    git log --format=%s "$before..HEAD" | grep -q -x 'Conform ADRs: fix filenames and titles' && ok "an ADR commit followed the re-run" || fail "no ADR commit"
    [ -f docs/adr/0004-retry-policy.md ] && ok "numberless ADR renamed" || fail "0004-retry-policy.md missing"
    [ -z "$(git status --porcelain -- docs)" ] && ok "docs/ is clean" || fail "docs/ is dirty"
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
  *) echo "unknown case: $case_" >&2; exit 2 ;;
esac
exit "$failed"
