#!/usr/bin/env bash
# Runs every tests/test_*.sh, a few at a time (each works in its own temp dirs; DF_TEST_JOBS, default 4).
# Prints each file's output in order. Non-zero exit if any file fails.
cd "$(dirname "$0")" || exit 1
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
ls test_*.sh | OUT="$out" xargs -P "${DF_TEST_JOBS:-4}" -I{} bash -c 'bash "$1" >"$OUT/$1" 2>&1 || touch "$OUT/$1.failed"' _ {}
rc=0
for t in test_*.sh; do
  echo "== $t"; cat "$out/$t"
  [ ! -e "$out/$t.failed" ] || rc=1
done
[ $rc -eq 0 ] && echo "ALL TEST FILES PASSED" || echo "SOME TEST FILES FAILED"
exit $rc
