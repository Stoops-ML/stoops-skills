#!/usr/bin/env bash
# Checks the mechanical facts of a finished /conform trial: the area file's
# shape, the bookkeeping in .drift-ignore and progress.md, and the drift check's
# decisions afterwards. Whether the requirements are the right ones, and whether
# their statuses match the evidence, stays a manual comparison against the spec.
#
#   bash tests/conform-trial-check.sh <trial-repo> <code> <area-file> <reviewed-source> <pending-source>
# For example, after reviewing aut in a repo built by conform-trial-setup.sh:
#   bash tests/conform-trial-check.sh ../stoops-trial-06 aut authentication.md src/auth/login.py src/billing/charge.py

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="${1:?usage: conform-trial-check.sh <trial-repo> <code> <area-file> <reviewed-source> <pending-source>}"
code="${2:?area code}"; file="${3:?area file}"; reviewed_src="${4:?reviewed source file}"; pending_src="${5:?pending source file}"
failed=0
fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }

cd "$repo" || exit 1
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
