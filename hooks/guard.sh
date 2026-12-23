#!/usr/bin/env bash
# PreToolUse(Bash) seat belt. Active only while a Dark Factory run holds a fresh lock.
# Deny-list, not a sandbox. Exit 2 blocks the call and returns stderr to the model.
set -u
g=$(git rev-parse --git-common-dir 2>/dev/null) || exit 0
m=$(dirname "$(cd "$g" && pwd)")
sr="$(dirname "$m")/.df-$(basename "$m")"
ttl=${DF_LOCK_TTL:-3600}; now=$(date +%s)
input=$(cat)
input0=$input
sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[ ]*:[ ]*"\([^"]*\)".*/\1/p' | head -1)

# Record the session's permission mode for `df mode` (the sign-off screen). Fail-open: never blocks.
# The unescaped key only occurs at the top level: inside tool_input its quotes are escaped.
# Only from a call that runs this plugin's df: another session in the same repo must not overwrite it.
pd=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd); pp=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd -P)
if [ -d "$sr" ] && [ -n "$pd" ] && { case $input in *"$pd/scripts/df"*|*"$pp/scripts/df"*) true;; *) false;; esac; }; then
  pm=$(printf '%s' "$input" | sed -n 's/.*"permission_mode"[ ]*:[ ]*"\([^"]*\)".*/\1/p' | head -1)
  [ -z "$pm" ] || printf '%s\n' "$pm" > "$sr/permission-mode" 2>/dev/null || true
  # Sessions that call df belong to a run; subagents share their parent's session id.
  [ -z "$sid" ] || grep -qxF -- "$sid" "$sr/guard-sessions" 2>/dev/null || printf '%s\n' "$sid" >> "$sr/guard-sessions" 2>/dev/null || true
fi

# Active when at least one run has a lock whose heartbeat is fresh (a corrupt heartbeat counts as
# fresh: the conservative choice). A crashed run stops arming the guard once its lock goes stale.
active=0; worktrees=""
for lf in "$sr"/*/lock; do
  [ -f "$lf" ] || continue
  hb=$(sed -n 's/^heartbeat=//p' "$lf")
  case "$hb" in ''|*[!0-9]*) fresh=1;; *) [ $((now - hb)) -lt "$ttl" ] && fresh=1 || fresh=0;; esac
  if [ "$fresh" = 1 ]; then
    active=1
    w=$(sed -n 's/^worktree=//p' "$(dirname "$lf")/run.conf" 2>/dev/null)
    [ -n "$w" ] && worktrees="$worktrees $w"
  fi
done
[ "$active" = 1 ] || exit 0
# Another session in the same repo, one that never called df, is not the run's business.
# No id, or no session known yet: guarded.
[ -z "$sid" ] || [ ! -s "$sr/guard-sessions" ] || grep -qxF -- "$sid" "$sr/guard-sessions" || exit 0

# Judge the command only: a description or path that mentions "git push" is not one. An unescaped
# "command" key cannot occur inside a JSON string. Not found: judge the whole input.
cmd=$(printf '%s' "$input" | sed -nE 's/.*"command"[ ]*:[ ]*"(([^"\\]|\\.)*)".*/\1/p' | head -1)
[ -z "$cmd" ] || input="\"command\":\"$cmd\""
# The hidden checks: the roles that must not see them cannot open them. The hook input names the subagent
# (absent in the main session). ponytail: a path a script builds at run time is not seen; the canary scan is behind it.
role=$(printf '%s' "$input0" | sed -nE 's/^(([^"\\]|\\.|"([^"\\]|\\.)*")*[,{])?[ ]*"agent_type"[ ]*:[ ]*"([^"]*)".*/\4/p' | head -1)
case $role in dark-factory:builder|dark-factory:planner|dark-factory:retro)
  hidden() { echo "Dark Factory guard: blocked (the hidden checks are not for this role). Work from the files you were given." >&2; exit 2; }
  field() { printf '%s' "$input0" | sed -nE 's/.*"'"$1"'"[ ]*:[ ]*"(([^"\\]|\\.)*)".*/\1/p' | head -1; }
  # real <path>: absolute, without .., links resolved as far as the path exists
  real() { local p=$1 t=""; case $p in /*) ;; *) p="$PWD/$p";; esac
    while [ ! -d "$p" ] && [ "$p" != / ]; do t="/$(basename "$p")$t"; p=$(dirname "$p"); done; echo "$(cd "$p" && pwd -P)$t"; }
  srp=$(real "$sr")
  if [ -n "$cmd" ]; then
    v=$(printf '%s' "$cmd" | sed -e 's/\\"//g' -e 's/\\n/;/g' | tr -d "'\\\\")
    # Text that `cat > file` or tee takes from a here-document is written, not run.
    v=$(printf '%s' "$cmd" | sed -e 's/\\"//g' -e "s/'//g" | awk '{ gsub(/\\n/, "\n"); print }' | awk '
      tag!="" { if ($0==tag) tag=""; next }
      { print }
      /(^|[;&| ])(cat|tee)[^|;&<]*<<-?[A-Za-z0-9_]+/ { tag=$0; sub(/.*<<-?/, "", tag); sub(/[^A-Za-z0-9_].*/, "", tag) }
      END { if (tag!="") print "cat .df-x/scenarios/ # unterminated: refused" }' | tr -d '\\')
    # Naming the run folder: no hidden-check path, no wildcard inside it, no recursive search of it.
    case $v in *.df-*)
      printf '%s\n' "$v" | tr ' \t;|&()<>`=' '\n\n\n\n\n\n\n\n\n\n\n' | grep -Eqi '(^|/)scen[^/]*(/|$)|(\.df-|\$)[^ ]*[*?[]|(^|/)S[0-9*?[]+\.md$' && hidden
      printf '%s\n' "$v" | tr ';|&' '\n\n\n' | grep -E '(^|[^A-Za-z0-9_.-])(find|tree|rg|(grep|ls)[ ](.*[ ])?-[A-Za-z]*[rR][A-Za-z]*)[ ]' | grep -Eq '\.df-|\$[A-Za-z{]' && hidden
      # After a cd into it, until the next cd: no wildcard and no recursive search either.
      printf '%s\n' "$v" | tr ';|&()`' '\n\n\n\n\n\n' | awk '
        /^[ ]*(cd|pushd)[ ]/ { inside = ($2 ~ /\.df-/ || $2 ~ /^\$(R|RD|RUN|run|rd)/); next }
        inside && (/[*?[]/ || /(^|[ \/])(find|tree|rg)([ ]|$)/ || /(^|[ \/])(grep|ls)[ ](.*[ ])?-[A-Za-z]*[rR]/) { bad=1 }
        END { exit !bad }' && hidden;; esac
    # a recursive search that starts above the working copy
    printf '%s\n' "$v" | grep -Eq '(^|[^A-Za-z])(grep[ ].*-[A-Za-z]*[rR]|find|tree|rg|ls[ ].*-[A-Za-z]*R)[^;|&]*[ ](\.\./?|(\.\./)+\.\.|/|~/?)([ ;|&]|$)' && hidden
  else
    v=$(field file_path)
    if [ -n "$v" ]; then case "$(real "$v")/" in "$srp"/*/[sS][cC][eE][nN][aA][rR][iI][oO][sS]/*) hidden;; esac
    else # Grep, Glob: the folder searched, down to the first wildcard, must not hold the run state or lie inside it
      base=$(field path); base=${base:-$PWD}; g=$(field glob); case $input0 in *'"Glob"'*) g=$(field pattern);; esac
      case $g in /*) base=$g;; ?*) base="$base/$g";; esac
      case $base in *[*?[{]*) base=${base%%[*?[\{]*}; base="${base%/*}/";; esac
      b=$(real "$base")
      if [ ! -f "$b" ]; then case "$srp/" in "${b%/}"/*) hidden;; esac; fi
      case "$b/" in "$srp"/*) [ ! -d "$b" ] || hidden; case $b in */[sS]cenarios/*) hidden;; esac;; esac
    fi
  fi;;
esac
[ -n "$cmd" ] || case $input0 in *'"tool_name":"Bash"'*|*'"tool_name": "Bash"'*) ;; *'"tool_name"'*) exit 0;; esac # a file read: nothing else to judge

# Two views of it, so quoting hides nothing. plain: quotes and escapes dropped. folded: a quoted string is one
# word (its spaces and ; | & become _). A rule that matches either view blocks. One line per ; | & or newline in segs.
typed=$(printf '%s' "${cmd:-$input}" | sed -e 's/\\\\\\n/ /g' -e 's/\\n/;/g' -e 's/\\t/ /g' -e 's/\\"/"/g' -e 's/\\\\/\\/g')
plain=$(printf '%s' "$typed" | tr -d "\"'\\\\")
folded=$(printf '%s\n' "$typed" | awk -v sq="'" '{ q=""; o=""
  for (i=1; i<=length($0); i++) { c=substr($0,i,1)
    if (c=="\\" && q!=sq) { i++; c=substr($0,i,1); if (c ~ /[ ;|&]/) c="_"; o=o c; continue }
    if (q=="" && (c=="\"" || c==sq)) { q=c; continue }
    if (c==q) { q=""; continue }
    if (q!="" && c ~ /[ ;|&]/) c="_"
    o=o c }
  print o }')
both=$(printf '%s\n%s\n' "$plain" "$folded"); segs=$(printf '%s\n' "$both" | tr ';|&' '\n\n\n')
has() { printf '%s\n' "$segs" | grep -Eq "$1"; }
line() { printf '%s\n' "$both" | grep -Eq "$1"; }

deny() { echo "Dark Factory guard: blocked ($1). Use a different approach or ask the user." >&2; exit 2; }

# git push with any git options before it. ponytail: aliases and `git send-pack` are not seen.
has '(^|[^A-Za-z0-9_.-])git([ ]+(-[Cc]|--git-dir|--work-tree|--namespace|--exec-path|--super-prefix|--config-env|--attr-source)[ ]+[^ ]+|[ ]+-[^ ]+)*[ ]+push([^A-Za-z0-9_.-]|$)' && deny "git push"
# Merging or writing to the remote through gh: only `df land` does that, after its checks.
gho='([ ]+(-R|--repo)[ ]+[^ ]+|[ ]+-[^ ]+)*'
has "(^|[^A-Za-z0-9_.-])gh$gho[ ]+(pr$gho[ ]+merge|repo$gho[ ]+delete)([^A-Za-z0-9_-]|\$)" && deny "merging or deleting through gh"
# gh api: a plain read only. Any method or field flag, or a mutation, is refused, an explicit GET too: a read can use ?q=.
line '(^|[^A-Za-z0-9_.-])gh[ ]+api[ ](.*[ ])?(-[A-Za-z]*[XfF]|--(method|field|raw-field|input)|.*mutation)' && deny "gh api with a method or fields; for a read use a plain URL with ?name=value"
# A command inside `sh -c` or `eval` can quote again, which the two views do not follow: judge it by its words.
if line '(^|[^A-Za-z0-9_])((ba|z|da|k)?sh[ ]+(.*[ ])?-[A-Za-z]*c|eval)[ ]'; then
  printf '%s\n' "$plain" | grep -Eq '(git[ ].*[ ]push|gh[ ].*[ ](merge|delete))([^A-Za-z0-9_.-]|$)|(curl|wget)[ ].*\|[ ]*(sudo[ ]+)?(ba|z|da|k)?sh([^A-Za-z0-9_.-]|$)' && deny "push, merge or download-and-run inside sh -c or eval"
fi

# A seat belt, not a sandbox: shell syntax is not parsed. A forced or recursive rm whose text holds
# anything that can hide a separator or a path (a tab, a backslash, an unbalanced quote, which means a
# quoted ;&|, a brace, $( ${ or a backtick) is denied outright instead of being understood.
# JSON escapes: \" becomes a marker, a backslash-newline joins its lines (the backslash stays), \n splits,
# a tab becomes a backslash word. Raw control characters cannot occur in JSON, so the marker is safe.
q=$(printf '\001'); bs='\'; nl='
'
s=${input//"$bs\""/$q}; s=${s//"$bs$bs${bs}n"/" $bs "}; s=${s//"${bs}n"/$nl}; s=${s//"${bs}t"/" $bs "}
# The one exception, one fixed shape and nothing else: `find . [-name <pattern without />] [-type f|d]... -exec rm -rf {} \;`
# (or `{} +`) as the whole command. It starts at `.`, follows no links, and only its ending is set aside.
qc="[$q']?"
find_rm='"command" *: *"find [.](( -type [fd]| -name '"$qc"'[A-Za-z0-9_.*?-]+'"$qc"')*) (-exec rm -(r|f|rf|fr) [{][}] (\\\\;|[+]))"'
[[ $s =~ $find_rm ]] && s=${s/"${BASH_REMATCH[3]}"/}
set -f
while IFS= read -r seg; do
  seg=${seg#*rm}; rf=0
  for t in $seg; do case "$t" in --recursive|--force|-[!-]*[rRfF]*|-[rRfF]*) rf=1;; esac; done
  [ "$rf" = 1 ] || continue
  case "$seg" in *"$bs"*|*[{}\`]*|*'$('*|*'${'*) deny "forced or recursive rm with an escape, brace or substitution";; esac
  d=${seg//[!$q]/}; o=${seg//[!\']/}
  [ $((${#d} % 2)) = 0 ] && [ $((${#o} % 2)) = 0 ] || deny "forced or recursive rm with a quoted separator"
done < <(printf '%s\n' "$s" | grep -aoE '(^|[^A-Za-z0-9_.-])rm [^;&|"]*')
set +f

# recursive or forced rm: relative paths are fine; absolute paths must be inside an active worktree.
# Quotes are dropped first (a quoted target is the same target), JSON newlines and tabs split commands.
# ponytail: deny-list on the words as typed; a variable or glob in a relative target is not resolved.
set -f
while IFS= read -r seg; do
  rec=0; frc=0
  for t in ${seg#rm}; do case "$t" in --recursive|-[!-]*[rR]*|-[rR]*) rec=1;; --force|-[!-]*[fF]*|-[fF]*) frc=1;; esac; done
  [ "$rec$frc" != 00 ] || continue
  for t in ${seg#rm}; do
    case "$t" in -*) continue;; esac
    case "$t" in
      /*) ok=0
          case "$t" in */..|*/../*) deny "recursive delete outside the worktree";; esac
          # A glob, brace, variable or substitution is not the literal path it looks like.
          case "$t" in *[!A-Za-z0-9._/+@=,:-]*) deny "delete of a path that is not a literal path";; esac
          # Without -r/-R only single files can go; temporary ones are fine (checks create and delete them).
          [ "$rec" = 1 ] || case "$t" in /tmp/?*|/private/tmp/?*|/var/folders/?*|/private/var/folders/?*)
            case "$t" in *[!A-Za-z0-9._/-]*) ;; *) ok=1;; esac;; esac
          for w in $worktrees; do
            case "$t" in "$w"|"$w"/*) ok=1;; esac
            # a chunk's sub-worktree is <worktree>-c<NN> or <worktree>-cFX-<n>, nothing else
            case "$t" in "$w"-c*) sub=${t#"$w"-c}; sub=${sub%%/*}
              case "$sub" in [0-9]|[0-9][0-9]|[0-9][0-9][0-9]) ok=1;;
                FX-?*) case "${sub#FX-}" in *[!0-9]*) ;; *) ok=1;; esac;; esac;; esac
          done
          [ "$ok" = 1 ] || deny "recursive delete outside the worktree";;
      '~'*|'$HOME'*|..|../*|*/..|*/../*|'*') deny "recursive delete outside the worktree";;
    esac
  done
done < <(printf '%s' "$input" | sed 's/\\"//g; s/'"'"'//g; s/\\[nt]/;/g' | grep -oE 'rm([ ]+-[-a-zA-Z]+)+[ ]+[^;&|"]*')
set +f

sh='([^ ]*/)?(ba|z|da|k)?sh'; stdin='([^ ]*/)?(python[0-9.]*|node|perl|ruby)[ ]*(-[ ]*)?'
line "(curl|wget)[^;]*\\|[ ]*(sudo[ ]+)?($sh([^A-Za-z0-9_.-]|\$)|$stdin([;|&]|\$))" && deny "pipe to shell"
line "(sh|source|\\.)[ ]+(-c[ ]+)?[<\$]\\([ ]*(curl|wget)" && deny "download and run"
# Reading about a migration (grep, --check, --plan) is not running one.
risky=$(printf '%s\n' "$segs" | grep -Ev '^[ ]*(grep|rg|git[ ]+(grep|log))[ ][^$`<>()]*$|^[ ]*(python[0-9.]*[ ]+)?[^ ]*manage\.py[ ]+migrate([ ][^#$`<>()]*)?[ ]--(check|plan)([ ][^#$`<>()]*)?$')
if printf '%s\n' "$risky" | grep -Eqi 'DROP[ ]+(TABLE|DATABASE|SCHEMA)|TRUNCATE[ ]|db:migrate|migrate[ ]+(deploy|up)|manage\.py[ ]+migrate|alembic[ ]+upgrade|prisma[ ]+migrate'; then
  printf '%s\n' "$plain" | grep -Eq 'df_[a-z0-9_]+' || deny "migration or destructive SQL against a non-run database"
fi
exit 0
