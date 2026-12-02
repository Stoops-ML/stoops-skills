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
# The "re-run changes nothing" fact is checked here only as a clean tree; the
# re-run itself is followed by hand (the skill reads the repo as fully conformed).

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="${1:?usage: conform-trial-check.sh <trial-repo> (--empty | <code> <area-file> <reviewed-source> <pending-source>)}"
code="${2:?area code (or --empty)}"; file="${3:-}"; reviewed_src="${4:-}"; pending_src="${5:-}"
if [ "$code" != "--empty" ]; then : "${file:?area file}" "${reviewed_src:?reviewed source file}" "${pending_src:?pending source file}"; fi
failed=0
fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }

cd "$repo" || exit 1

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
