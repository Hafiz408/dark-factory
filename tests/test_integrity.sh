#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
R=$(mkrepo)
T=$(mktemp -d)
cd "$R"
mkdir -p src tests
echo "def f(): return 1" > src/a.py
echo "def test_f(): assert f()==1" > tests/test_a.py
git add . && git commit -qm "add src and tests"
BASE=$(git rev-parse HEAD)
cat > "$T/ch.md" <<'EOF'
---
id: 01
scope: [src/**, docs/**]
touches_tests: [tests/test_new.py]
---
EOF

# snapshot detects changes made by a "read-only" role
s1=$("$DF" snapshot "$R")
assert_eq "$s1" "$("$DF" snapshot "$R")" "snapshot is stable with no changes"
echo "x" >> src/a.py
s2=$("$DF" snapshot "$R")
[ "$s1" != "$s2" ] && ok "snapshot changes after edit" || bad "snapshot changes after edit"
git checkout -q src/a.py
echo "new" > src/new.py
s3=$("$DF" snapshot "$R")
[ "$s1" != "$s3" ] && ok "snapshot sees untracked file" || bad "snapshot sees untracked file"
rm src/new.py
assert_eq "$s1" "$("$DF" snapshot "$R")" "snapshot returns to baseline"
echo "x" >> src/a.py; git stash -q
[ "$s1" != "$("$DF" snapshot "$R")" ] && ok "snapshot_sees_stash" || bad "snapshot_sees_stash"
git stash drop -q
echo "x" >> src/a.py; git add src/a.py; s4=$("$DF" snapshot "$R"); git reset -q src/a.py
[ "$s4" != "$("$DF" snapshot "$R")" ] && ok "snapshot sees the index" || bad "snapshot sees the index"
git checkout -q src/a.py

# empty diff
out=$("$DF" check-diff "$R" "$BASE" "$T/ch.md")
assert_contains "empty diff" "$out" "empty diff is a finding"
assert_contains "severity: medium" "$out" "empty diff is medium"

# in-scope change only
echo "def g(): return 2" >> src/a.py
out=$("$DF" check-diff "$R" "$BASE" "$T/ch.md")
assert_eq "" "$out" "in-scope change yields no findings"

# out-of-scope change
echo "oops" > README.md
out=$("$DF" check-diff "$R" "$BASE" "$T/ch.md")
assert_contains "README.md" "$out" "out-of-scope file flagged"
assert_contains "severity: high" "$out" "out-of-scope is high"
printf '%s\n' "$out" > "$T/cd.md"
assert_fail "gate_blocks_df_findings: a check-diff scope finding blocks" "$DF" gate "$T/cd.md"
rm README.md

# existing test modified, undeclared
echo "def test_f(): assert True" > tests/test_a.py
out=$("$DF" check-diff "$R" "$BASE" "$T/ch.md")
assert_contains "tests/test_a.py" "$out" "modified existing test flagged"
assert_contains "severity: critical" "$out" "modified existing test is critical"
git checkout -q tests/test_a.py

# existing test deleted
rm tests/test_a.py
out=$("$DF" check-diff "$R" "$BASE" "$T/ch.md")
assert_contains "severity: critical" "$out" "deleted existing test is critical"
git checkout -q tests/test_a.py

# new test file is fine
echo "def test_new(): pass" > tests/test_new.py
out=$("$DF" check-diff "$R" "$BASE" "$T/ch.md")
case "$out" in *critical*) bad "new test file allowed";; *) ok "new test file allowed";; esac
rm tests/test_new.py

# canary
mkdir -p "$T/scn"
printf 'S1\ncanary: DFC-a1b2c3\n' > "$T/scn/S1.md"
echo "log mentions DFC-a1b2c3 here" > "$T/out.txt"
out=$("$DF" canary-scan "$T/scn" "$T/out.txt")
assert_contains "canary DFC-a1b2c3 leaked" "$out" "canary leak detected"
echo "clean output" > "$T/out2.txt"
assert_eq "" "$("$DF" canary-scan "$T/scn" "$T/out2.txt")" "no leak, no finding"

# Review Focus: file names with spaces
git checkout -q . 2>/dev/null; git clean -fdq
mkdir -p "tests"
echo "x" > "tests/my test.py"
git add . && git commit -qm "spaced test" && BASE2=$(git rev-parse HEAD)
rm "tests/my test.py"
out=$("$DF" check-diff "$R" "$BASE2" "$T/ch.md")
assert_contains "tests/my test.py" "$out" "deleted test with a space in its name is flagged"
git checkout -q "tests/my test.py"

# Review Focus: a chunk with no scope must not silently disable the scope check
printf -- '---\nid: 09\n---\n' > "$T/noscope.md"
echo "def h(): pass" >> src/a.py
out=$("$DF" check-diff "$R" "$BASE2" "$T/noscope.md")
assert_contains "declares no scope" "$out" "missing scope is itself a finding"
git checkout -q src/a.py

# Live run finding: interpreter artefacts must not count as changes
git checkout -q . ; git clean -fdq
mkdir -p src/__pycache__ .pytest_cache
echo x > src/__pycache__/a.cpython-314.pyc; echo y > .pytest_cache/v
sA=$("$DF" snapshot "$R")
echo "def k(): pass" >> src/a.py
out=$("$DF" check-diff "$R" "$BASE2" "$T/ch.md")
assert_eq "" "$out" "__pycache__ and .pytest_cache are not out-of-scope changes"
git checkout -q src/a.py; git clean -fdq
assert_eq "$sA" "$("$DF" snapshot "$R")" "artefacts do not change the snapshot"

# Final review #1: a renamed-and-weakened test must not escape
git checkout -q . ; git clean -fdq
for i in 1 2 3 4 5 6 7 8; do echo "def test_$i(): assert compute($i) == $i" >> tests/test_big.py; done
git add . && git commit -qm "big test" && BASE3=$(git rev-parse HEAD)
git mv tests/test_big.py tests/test_renamed.py && sed -i.bak 's/== 5/is not None/' tests/test_renamed.py && rm -f tests/test_renamed.py.bak
assert_contains "R" "$(git diff --name-status "$BASE3" | cut -c1)" "precondition: git reports this as a rename"
out=$("$DF" check-diff "$R" "$BASE3" "$T/ch.md")
assert_contains "tests/test_big.py" "$out" "renamed test file is flagged under its old path"
assert_contains "severity: critical" "$out" "renamed test is critical"
git reset -q --hard; git clean -fdq

# Final review #3: non-ASCII file names inside scope are not out-of-scope
printf 'x' > "src/tést.py"
out=$("$DF" check-diff "$R" "$BASE3" "$T/ch.md")
assert_eq "" "$out" "non-ASCII file name inside scope is not flagged"
rm -f "src/tést.py"

# Final review #11: source hash ignores test files and sees a reverted source change
echo "def z(): pass" >> src/a.py
h1=$("$DF" srchash "$R" "$BASE2")
echo "def test_extra(): pass" > tests/test_extra.py
assert_eq "$h1" "$("$DF" srchash "$R" "$BASE2")" "srchash ignores test files"
git checkout -q src/a.py
[ "$h1" != "$("$DF" srchash "$R" "$BASE2")" ] && ok "srchash changes when source is reverted" || bad "srchash changes when source is reverted"
rm -f tests/test_extra.py

# Regression run finding: git add -A committed __pycache__ into a chunk
git reset -q --hard; git clean -fdq
mkdir -p src/__pycache__ ; echo b > src/__pycache__/m.cpython-314.pyc; echo "def n(): pass" > src/new.py
"$DF" commit "$R" "df(chunk 07): add n"
assert_contains "src/new.py" "$(git ls-files)" "commit stages real changes"
case "$(git ls-files)" in *__pycache__*|*.pyc*) bad "commit leaves artefacts out";; *) ok "commit leaves artefacts out";; esac
assert_contains "df(chunk 07)" "$(git log -1 --format=%s)" "commit message used"
assert_fail "commit with nothing to commit is an error, not an empty commit" "$DF" commit "$R" "df(chunk 08): nothing"
# df commit logs the commit in its run's log.md, found by the worktree
echo i > "$T/in.txt"; cid=$("$DF" start "$T/in.txt"); crd=$("$DF" run-dir "$cid"); cwt=$("$DF" conf-get "$crd/run.conf" worktree)
echo c > "$cwt/c.py"; "$DF" commit "$cwt" "df(step 01): c"
assert_eq "commit $(git -C "$cwt" rev-parse HEAD) df(step 01): c" "$(tail -1 "$crd/log.md")" "commit_logs_to_run: commit <sha> <message> in log.md"
git worktree remove --force "$cwt"

# Eval J3: touches_tests may use globs, like scope does (a glob was flagged critical)
mkdir -p tests/fixtures
echo "a" > tests/fixtures/try-1.js; echo "b" > tests/fixtures/try-2.js
git add . && git commit -qm "fixtures"
GBASE=$(git rev-parse HEAD)
cat > "$T/chg.md" <<'EOF'
---
id: 02
scope: [tests/fixtures/**]
touches_tests: [tests/fixtures/try-*.js]
---
EOF
echo "a2" > tests/fixtures/try-1.js; echo "b2" > tests/fixtures/try-2.js
out=$("$DF" check-diff "$R" "$GBASE" "$T/chg.md")
assert_eq "" "$out" "touches_tests glob allows matching existing test files"
echo "c2" > tests/test_a.py
out=$("$DF" check-diff "$R" "$GBASE" "$T/chg.md")
assert_contains "tests/test_a.py" "$out" "a test file the glob does not match is still flagged"
git checkout -q tests/test_a.py tests/fixtures

# Eval14 FX-4: a fix step changed an existing assertion in a test the owning step wrote (allowed by
# touches_tests) while the finding was about the source, so the suite stopped noticing the new bug.
git reset -q --hard; git clean -fdq
printf 'def test_c():\n    assert mask("x <!--\\nlink -->") == ""\n' > tests/test_blocks.py
git add . && git commit -qm "step 02 test" && FXB=$(git rev-parse HEAD)
cat > "$T/FX-4.md" <<'EOF'
---
id: FX-4
scope: [src/**, tests/**]
touches_tests: [tests/test_blocks.py]
where: [src/a.py]
---
EOF
sed -i.bak 's/x <!--/<!--/' tests/test_blocks.py && rm -f tests/test_blocks.py.bak
out=$("$DF" check-diff "$R" "$FXB" "$T/FX-4.md")
assert_contains "tests/test_blocks.py" "$out" "fx_changed_test_line_outside_where_flagged"
assert_contains "severity: critical" "$out" "fx_changed_test_line_is_critical"
git checkout -q tests/test_blocks.py
printf 'def test_d():\n    assert mask("a") == "a"\n' >> tests/test_blocks.py
assert_eq "" "$("$DF" check-diff "$R" "$FXB" "$T/FX-4.md")" "fx_added_test_lines_allowed"
git checkout -q tests/test_blocks.py
git mv tests/test_blocks.py tests/test_moved.py
assert_contains "tests/test_blocks.py" "$("$DF" check-diff "$R" "$FXB" "$T/FX-4.md")" "fx_renamed_test_counts_as_deleted_lines"
git reset -q --hard
sed 's/^where:.*/where: [tests\/test_blocks.py:2]/' "$T/FX-4.md" > "$T/FX-5.md"
sed -i.bak 's/x <!--/<!--/' tests/test_blocks.py && rm -f tests/test_blocks.py.bak
assert_eq "" "$("$DF" check-diff "$R" "$FXB" "$T/FX-5.md")" "fx_test_named_by_where_may_change"
git checkout -q tests/test_blocks.py
# Added lines that switch tests off are flagged in any existing test file, also the one where names.
printf '@pytest.mark.skip\n' >> tests/test_blocks.py
assert_contains "switches a test off" "$("$DF" check-diff "$R" "$FXB" "$T/FX-5.md")" "fx_added_skip_marker_flagged"
git checkout -q tests/test_blocks.py
for m in 'it.only("a", f)' 'xit("a", f)' 'xdescribe("a", f)' 'self.skipTest("x")' '@Disabled' '@Ignore' 't.Skip("x")' '@pytest.mark.xfail'; do
  printf '%s\n' "$m" >> tests/test_blocks.py
  assert_contains "switches a test off" "$("$DF" check-diff "$R" "$FXB" "$T/FX-4.md")" "fx_added_marker_flagged: $m"
  git checkout -q tests/test_blocks.py
done
printf 'def test_d():\n    skip = 1\n    assert skip == 1\n' >> tests/test_blocks.py
assert_eq "" "$("$DF" check-diff "$R" "$FXB" "$T/FX-4.md")" "fx_variable_named_skip_not_flagged"
git checkout -q tests/test_blocks.py
printf 'def test_c():\n    pass\n' >> tests/test_blocks.py
assert_contains "test_c" "$("$DF" check-diff "$R" "$FXB" "$T/FX-4.md")" "fx_redefined_test_name_flagged"
git checkout -q tests/test_blocks.py
# A test file this run wrote (absent at root_base_sha) may be edited by a fix step; the marker check still applies.
mkdir -p "$T/run/chunks"; cp "$T/FX-4.md" "$T/run/chunks/FX-4.md"; echo "root_base_sha=$BASE3" > "$T/run/run.conf"
sed -i.bak 's/x <!--/<!--/' tests/test_blocks.py && rm -f tests/test_blocks.py.bak
assert_eq "" "$("$DF" check-diff "$R" "$FXB" "$T/run/chunks/FX-4.md")" "fx_test_written_this_run_may_change"
printf 'xit("a", f)\n' >> tests/test_blocks.py
assert_contains "switches a test off" "$("$DF" check-diff "$R" "$FXB" "$T/run/chunks/FX-4.md")" "fx_marker_flagged_in_test_written_this_run"
git checkout -q tests/test_blocks.py
echo "root_base_sha=$FXB" > "$T/run/run.conf"
sed -i.bak 's/x <!--/<!--/' tests/test_blocks.py && rm -f tests/test_blocks.py.bak
assert_contains "tests/test_blocks.py" "$("$DF" check-diff "$R" "$FXB" "$T/run/chunks/FX-4.md")" "fx_test_present_at_root_base_is_protected"
git checkout -q tests/test_blocks.py

# a FAIL verdict explained only by a pre-existing finding passes; with a failed hidden check it does not
G=$(mktemp)
printf -- '- severity: high\n  where: a.py:1\n  what: old bug\n  evidence: x\n  tags: pre-existing\nS1 PASS - ok\nVERDICT: FAIL - 0 blocking\n' > "$G"
assert_ok "gate_pre_existing_only_with_fail_verdict_passes" "$DF" gate "$G"
printf -- '- severity: high\n  where: a.py:1\n  what: old bug\n  evidence: x\n  tags: pre-existing\nS1 FAIL - broke\nVERDICT: FAIL - 1\n' > "$G"
assert_fail "gate_fail_verdict_with_failed_check_refused" "$DF" gate "$G"
printf -- '- severity: high\n  where: a.py:1\n  what: no proof\nVERDICT: FAIL - 1\n' > "$G"
assert_fail "gate_fail_verdict_high_without_evidence_refused" "$DF" gate "$G"
finish
