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

# A suite that already fails before the change says nothing about the new tests: judge them file by file.
R3=$(mkrepo); cd "$R3" || exit 1
mkdir -p src tests
echo 'add() { echo $(($1 - $2)); }' > src/calc.sh; echo 'false' > tests/test_old.sh
git add . && git commit -qm "buggy add, one broken test"; B3=$(git rev-parse HEAD)
all='for t in tests/test_*.sh; do bash $t || exit 1; done'
rc3() { local rc=0; "$DF" redcheck "$R3" "$B3" "$all" "bash {file}" >"$T/out" 2>/dev/null || rc=$?; echo "$rc"; }
echo 'add() { echo $(($1 + $2)); }' > src/calc.sh
echo 'true' > tests/test_empty.sh
assert_eq "1" "$(rc3)" "redcheck_empty_test_refused_when_the_suite_already_fails"
echo '. src/calc.sh; [ "$(add 2 3)" = 5 ]' > "tests/test_a dd.sh"
assert_eq "0" "$(rc3)" "redcheck_one_file_proves_the_change (a space in its name)"
assert_contains "tests/test_empty.sh" "$(cat "$T/out")" "redcheck names the new test file that proves nothing"
rm tests/test_empty.sh "tests/test_a dd.sh"; echo '. src/calc.sh; [ "$(add 2 3)" = 6 ]' > tests/test_wrong.sh
assert_eq "3" "$(rc3)" "redcheck_unproven_when_no_new_test_file_passes_with_the_change"
echo '. src/calc.sh; [ "$(add 2 3)" = 5 ]' > tests/test_wrong.sh
rc=0; "$DF" redcheck "$R3" "$B3" "$all" "bash tests/x" >/dev/null 2>&1 || rc=$?
assert_eq "4" "$rc" "a one-file command without {file} is refused"
finish
