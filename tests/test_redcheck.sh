#!/usr/bin/env bash
# df redcheck: new tests must fail with the step's non-test changes reverted
. "$(dirname "$0")/lib.sh"
R=$(mkrepo); cd "$R" || exit 1
mkdir -p src tests
echo 'add() { echo $(($1 - $2)); }' > src/calc.sh
git add . && git commit -qm "buggy add"; BASE=$(git rev-parse HEAD)
wts() { git worktree list | wc -l | tr -d ' '; }
n0=$(wts)
rc_of() { local rc=0; "$DF" redcheck "$R" "$BASE" "$1" >"$T/out" 2>/dev/null || rc=$?; echo "$rc"; }
T=$(mktemp -d)

# no test changed (a docs-only or source-only step)
echo '# calc' > README.md
assert_eq "2" "$(rc_of 'exit 0')" "redcheck_no_tests_exit2"
assert_eq "redcheck: no tests changed" "$(cat "$T/out")" "redcheck_no_tests_exit2: message"
rm README.md

# the fix plus a test that exercises it, uncommitted: fails without the fix
echo 'add() { echo $(($1 + $2)); }' > src/calc.sh
echo '. src/calc.sh; [ "$(add 2 3)" = 5 ]' > tests/test_calc.sh
assert_eq "0" "$(rc_of 'bash tests/test_calc.sh')" "redcheck_red_ok"
assert_eq "redcheck: ok, new tests fail without the change" "$(cat "$T/out")" "redcheck_red_ok: message"
assert_eq "add() { echo \$((\$1 + \$2)); }" "$(cat src/calc.sh)" "the worktree keeps its change"
# eval round 3: the test command named the worktree by absolute path, so the old-code copy ran the new code
assert_eq "0" "$(rc_of "cd $R && bash $R/tests/test_calc.sh")" "redcheck_rewrites_worktree_path"

# a test that passes without the change, committed this time
echo '[ 1 = 1 ]' > tests/test_calc.sh; echo 'helper' > src/new.sh
git add . && git commit -qm "fix with a tautology"
assert_eq "1" "$(rc_of 'bash tests/test_calc.sh && test ! -e src/new.sh')" "redcheck_tautology_exit1 (a file added since base is removed)"
assert_eq "redcheck: new tests pass without the change" "$(cat "$T/out")" "redcheck_tautology_exit1: message"

rc=0; "$DF" redcheck "$R" 0000000000000000000000000000000000000000 'exit 0' >/dev/null 2>&1 || rc=$?
assert_eq "4" "$rc" "redcheck_infra_exit4: a base that is not found is exit 4, not 1"
assert_eq "$n0" "$(wts)" "redcheck_cleans_temp_worktree"
# round 1 feature eval: an editable install in the linked .venv pointed at the worktree, so old-code tests ran new code
R2=$(mkrepo); cd "$R2" || exit 1
mkdir -p src tests
echo 'def add(a, b): return a - b' > src/calc.py; echo .venv > .gitignore
git add . && git commit -qm "buggy add"; B2=$(git rev-parse HEAD)
python3 -m venv --without-pip .venv
sp=$(.venv/bin/python -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])')
echo "$(pwd -P)/src" > "$sp/editable.pth"
echo 'def add(a, b): return a + b' > src/calc.py
echo 'import calc; assert calc.add(2, 3) == 5' > tests/test_calc.py
assert_ok "the editable install imports the worktree" .venv/bin/python tests/test_calc.py
rc=0; "$DF" redcheck "$R2" "$B2" '.venv/bin/python tests/test_calc.py' >"$T/out" 2>/dev/null || rc=$?
assert_eq "0" "$rc" "redcheck_editable_install_runs_old_code"
finish
