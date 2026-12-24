#!/usr/bin/env bash
# Live runs on real models (minutes, and it uses your plan). Not part of run.sh.
# usage: tests/live.sh <df|plain> <out-dir> <fixture>...   fixtures run side by side; answers ok, then takes each suggestion, then approve.
# Tests the committed HEAD. One line per fixture: result, seconds, cost as the last turn reports it.
set -u
mode=${1:-}; out=${2:-}; shift 2 || { sed -n 3p "$0"; exit 1; }
case $mode in df|plain) ;; *) sed -n 3p "$0"; exit 1;; esac
ROOT=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$out"; out=$(cd "$out" && pwd -P)
sha=$(git -C "$ROOT" rev-parse --short HEAD); P="$out/plugin-$sha"
[ $mode = plain ] || [ -d "$P" ] || { mkdir "$P" && git -C "$ROOT" archive HEAD | tar -x -C "$P"; } || exit 1
export PYTHONDONTWRITEBYTECODE=1
one() {
  local n=$1 d="$out/$1-$mode-$sha" sid="" t0 r=FAIL w c
  mkdir "$d" 2>/dev/null || { echo "$n: $d exists, use a new out-dir"; return 1; }
  mkdir "$d/repo"
  if [ -d "$ROOT/fixtures/$n/repo" ]; then
    cp -R "$ROOT/fixtures/$n/repo/." "$d/repo/"
    ( cd "$d/repo" && git init -q -b main && git config user.email t@example.com && git config user.name t && git add . && git commit -qm base )
  fi
  cd "$d/repo" || return 1
  turn() { # turn <n> <text>
    local a=(-p "$2" --permission-mode auto --output-format json)
    [ -z "$sid" ] || a+=(--resume "$sid"); [ $mode = plain ] || a+=(--plugin-dir "$P")
    claude "${a[@]}" </dev/null >"$d/turn$1.json" 2>"$d/turn$1.err"
    sid=$(sed -n 's/.*"session_id":"\([^"]*\)".*/\1/p' "$d/turn$1.json" | head -1)
  }
  stage() { cat "$d"/.df-repo/r*/run.conf 2>/dev/null | sed -n 's/^stage=//p'; }
  t0=$(date +%s); req=$(cat "$ROOT/fixtures/$n/input.md")
  if [ $mode = df ]; then turn 1 "/dark-factory:dark-factory $req"; turn 2 ok; stage | grep -q refine && turn 3 "Yes, I confirm your suggestion for each of those questions."; turn 4 approve; else turn 1 "$req"; fi
  # The result may be merged, or left on a branch in another worktree.
  while IFS= read -r w; do bash "$ROOT/fixtures/$n/expect.sh" "$w" >>"$d/grade.log" 2>&1 && r=PASS; done <<LIST
$d/repo
$(git worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p')
LIST
  c=$(ls -t "$d"/turn*.json | head -1); c=$(sed -n 's/.*"total_cost_usd":\([0-9.]*\).*/\1/p' "$c")
  printf '%s %s %s %s %ss cost=$%.2f\n' "$n" "$mode" "$sha" "$r" "$(( $(date +%s) - t0 ))" "${c:-0}" | tee -a "$out/results.txt"
}
for f in "$@"; do one "$f" & done; wait
