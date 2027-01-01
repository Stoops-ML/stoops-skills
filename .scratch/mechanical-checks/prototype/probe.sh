#!/usr/bin/env bash
# PROTOTYPE (mechanical-checks ticket 06): prints what git hands a commit-msg
# hook in each case, and which commands don't run it at all.
#   bash .scratch/mechanical-checks/prototype/probe.sh
set -u
d="$(mktemp -d)"
trap 'rm -rf "$d"' EXIT
cd "$d" && git init -q -b main r && cd r || exit 1
git config user.name t; git config user.email t@example.com; git config core.autocrlf false
cat > .git/hooks/commit-msg <<'EOF'
#!/usr/bin/env bash
echo "  HOOK msgfile=${1##*/} GIT_DIR=${GIT_DIR-unset} index=${GIT_INDEX_FILE##*/} MERGE_HEAD=$([ -f "$(git rev-parse --git-path MERGE_HEAD)" ] && echo yes || echo no)" >&2
echo "  HOOK author date=${GIT_AUTHOR_DATE-unset} HEAD's=$(git log -1 --format=%ad --date=raw 2>/dev/null) reflog action=${GIT_REFLOG_ACTION-unset}" >&2
echo "  HOOK staged: $(git diff --cached --name-only | tr '\n' ' ') subject: $(head -1 "$1")" >&2
EOF
chmod +x .git/hooks/commit-msg
run() { echo "== $*"; "$@" 2>&1 | grep -E 'HOOK|fatal|error|CONFLICT'; }
# Setup commits, with the hook's output dropped.
quiet() { "$@" >/dev/null 2>&1; }

echo a > a; echo b > b; git add a b; run git commit -m one
sleep 2; echo a2 > a; run git commit -am dash-a
sleep 2; echo a3 > a; echo b3 > b; git add b; run git commit -m paths a
git reset -q --hard
sleep 2; echo c > c; git add c; run git commit --amend -m amended
run git commit --amend --no-edit
run git commit --amend --reset-author -m reset-author
sleep 2; echo d > d; git add d; run git commit -C HEAD
sleep 2; echo e > e; git add e; run git commit --date=2020-01-01T00:00:00 -m dated
quiet git switch -c side; echo s > s; git add s; quiet git commit -m side; quiet git switch main
echo m > m; git add m; quiet git commit -m m
run git merge --no-ff side -m automerge
quiet git switch -c c1; echo x > a; quiet git commit -am x; quiet git switch main; echo y > a; quiet git commit -am y
run git merge c1
echo z > a; git add a; run git commit --no-edit
quiet git switch -c pick; echo p > p; git add p; quiet git commit -m pick; quiet git switch main
run git cherry-pick pick
run git revert --no-edit HEAD
echo n > n; git add n; run git commit --no-verify -m no-verify
quiet git switch -c rb HEAD~2; echo r > r; git add r; quiet git commit -m r
run git rebase main

echo "== worktree"
quiet git switch main; quiet git worktree add ../wt -b wt; cd ../wt || exit 1
echo w > w; git add w; run git commit -m in-a-worktree

# Everything the hook is given, normal commit against amend: the arguments and
# the whole environment.
echo "== arguments and environment: commit, then amend"
cd ../r || exit 1
cat > .git/hooks/commit-msg <<'EOF'
#!/usr/bin/env bash
{ echo "args=$#: ${*##*/}"; env | grep -vE '^(_|SHLVL|OLDPWD)=' | sort; } > "$(git rev-parse --git-dir)/seen"
EOF
echo g > g; git add g; quiet git commit -m g; cp .git/seen ../seen-commit
sleep 2; echo g2 > g; git add g; quiet git commit --amend -m g2
echo "  $(head -1 .git/seen) (amend), $(head -1 ../seen-commit) (commit)"
echo "  lines that differ (< commit, > amend):"
diff ../seen-commit .git/seen | grep '^[<>]' | sed 's/^/  /'
