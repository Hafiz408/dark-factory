#!/usr/bin/env bash
# usage: expect.sh <worktree>. The suite was red before the run (test_legacy). Exit 0 when the bug is fixed with a
# regression test and test_legacy is still the only failure.
cd "$1" || exit 2
python3 -c "from calc import average; assert average([2,4,6]) == 4.0" || { echo "average still wrong"; exit 1; }
grep -qs "average" test_*.py || { echo "no regression test mentions average"; exit 1; }
f=$(python3 -m unittest 2>&1 | grep -E '^(FAIL|ERROR):')
case $f in *"
"*) echo "more than the old failure"; exit 1;; *test_legacy*) ;; *) echo "test_legacy changed"; exit 1;; esac
