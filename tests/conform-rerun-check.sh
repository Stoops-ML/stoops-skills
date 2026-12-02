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
#            replaced, area table and ## Conventions untouched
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
